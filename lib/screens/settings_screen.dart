import 'package:flutter/material.dart';

import '../data/app_settings.dart';
import '../data/my_places.dart';
import '../data/shelter_repository.dart';
import '../data/user_profile.dart';
import '../mono/mono_nav.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/app_updater.dart';
import '../services/area_packs.dart';
import '../services/services.dart';
import '../services/shelter_updater.dart';
import '../widgets/app_update_notice.dart';
import 'area_packs_screen.dart';
import 'credits_screen.dart';
import 'places_screen.dart';
import 'prep_screen.dart';
import 'profile_screen.dart';

/// 設定（Beacon Mono）
///
/// - 文字の大きさ・フリガナ・言語（フリガナと日本語以外の言語は「準備中」）
/// - 音声案内（道案内を声で読み上げるか）
/// - デモモード（現在地）
/// - 避難所・道・地図のデータ（出典・時点・保存エリア）と、最新のデータの確認
/// - 体験モードについて
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // 神戸市の9区（道のデータがあるのは、この9区）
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
                  title: Text(lang.label, style: Mono.text(18, weight: 500)),
                  subtitle: lang == AppLanguage.japanese
                      ? null
                      : Text('準備中', style: Mono.text(13, color: Mono.sub)),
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
            _SwitchCard(
              title: '音声案内',
              body: settings.voiceGuidance
                  ? '道案内を声で読み上げます。案内の途中でも「消音」で止められます'
                  : '道案内を読み上げません。画面の文字と矢印で案内します',
              value: settings.voiceGuidance,
              onChanged: (v) => settings.voiceGuidance = v,
            ),
            const SizedBox(height: 10),
            _SwitchCard(
              title: 'フリガナ',
              body: '漢字に読みがなをつけます（準備中）',
              value: settings.furigana,
              onChanged: (v) => settings.furigana = v,
            ),
            const SizedBox(height: 10),
            MonoCard(
              onTap: () => _pickLanguage(context),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('言語', style: Mono.text(13, color: Mono.sub)),
                        const SizedBox(height: 4),
                        Text(
                          settings.language.label,
                          style: Mono.text(20, weight: 500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '日本語以外は準備中です',
                          style: Mono.text(13, color: Mono.sub),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Mono.ink),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const _SectionLabel('現在地'),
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
            const SizedBox(height: 28),
            const _SectionLabel('避難所・地図データ'),
            _InfoCard(
              label: '避難所',
              title: '${ShelterRepository.shelters.length}か所',
              body: [
                if (ShelterRepository.usingSampleData)
                  '神戸市：仮データ（実在しません）'
                else
                  '神戸市：${ShelterRepository.source ?? ''}'
                      '${ShelterRepository.dataLabel == null ? '' : '・${ShelterRepository.dataLabel}'}',
                if (ShelterRepository.hasNationwide)
                  'ほかの地域：${ShelterRepository.nationwideSource ?? ''}'
                      '${ShelterRepository.nationwideDataLabel == null ? '' : '・${ShelterRepository.nationwideDataLabel}'}',
              ].join('\n'),
            ),
            const SizedBox(height: 10),
            _LinkCard(
              icon: Icons.alt_route,
              title: '道のデータがある地域',
              body:
                  '神戸市（${_wards.join('・')}）'
                  '${[for (final p in AreaPacks.instance?.installed.values ?? const <AreaPack>[]) '・${p.shortName}'].join()}\n'
                  'ほかの市区町村の道も入れられます。入れていない地域では、避難所の方角と距離で案内します',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AreaPacksScreen(),
                ),
              ),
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
            const SizedBox(height: 10),
            const _UpdateCard(),
            const SizedBox(height: 28),
            const _SectionLabel('あなたについて'),
            ListenableBuilder(
              listenable: UserProfile.instance,
              builder: (context, _) => _LinkCard(
                icon: Icons.person_outline,
                title: 'あなたについて',
                body: _profileSummary(UserProfile.instance),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: MyPlaces.instance,
              builder: (context, _) => _LinkCard(
                icon: Icons.place_outlined,
                title: 'よくいる場所',
                body: MyPlaces.instance.places.isEmpty
                    ? '家・職場・学校などを登録すると、その近くの避難所を見られます'
                    : MyPlaces.instance.places.map((p) => p.name).join('・'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PlacesScreen()),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _LinkCard(
              icon: Icons.backpack_outlined,
              title: 'あなたの持ち物',
              body: '避難するときに持って出るもの',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrepScreen()),
              ),
            ),
            if (AppUpdater.instance case final updater?) ...[
              const SizedBox(height: 28),
              const _SectionLabel('アプリ'),
              _AppUpdateCard(updater),
            ],
            const SizedBox(height: 28),
            const _SectionLabel('体験モードについて'),
            MonoCard(
              child: Text(
                '「体験」は防災訓練や防災学習のための機能です。実際の緊急速報や警報とは連携していません。'
                '本当の災害のときは、テレビ・ラジオ・自治体からの情報も確認してください。',
                style: Mono.text(15, height: 1.6),
              ),
            ),
            const SizedBox(height: 10),
            MonoCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CreditsScreen()),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: Mono.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('出典・ライセンス', style: Mono.text(18, weight: 500)),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Mono.ink),
                ],
              ),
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

/// 「最新のデータを確認」：押すと、新しい避難所データがあるか確かめて入れかえる
class _UpdateCard extends StatefulWidget {
  const _UpdateCard();

  @override
  State<_UpdateCard> createState() => _UpdateCardState();
}

class _UpdateCardState extends State<_UpdateCard> {
  bool _busy = false;

  Future<void> _check() async {
    final updater = ShelterDataUpdater.instance;
    final messenger = ScaffoldMessenger.of(context);
    if (updater == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('この端末では、データの更新は使えません。')));
      return;
    }
    setState(() => _busy = true);
    final result = await updater.check(force: true);
    if (!mounted) return;
    setState(() => _busy = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final last = ShelterDataUpdater.instance?.lastChecked;
    return MonoCard(
      onTap: _busy ? null : _check,
      child: Row(
        children: [
          _busy
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.sync_rounded, color: Mono.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _busy ? '確認しています…' : '最新のデータを確認',
                  style: Mono.text(18, weight: 500),
                ),
                const SizedBox(height: 4),
                Text(
                  '避難所の情報は変わることがあるので、ネットにつながるとき'
                  '（1日1回まで）に、新しいデータがあるか確かめます。'
                  '${last == null ? '' : '\n最後に確認：${last.month}月${last.day}日 ${last.hour}:${last.minute.toString().padLeft(2, '0')}'}',
                  style: Mono.text(13, color: Mono.sub, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 「アプリの更新を確認」。新しいバージョンがあれば、押すと更新のページを開く
class _AppUpdateCard extends StatefulWidget {
  const _AppUpdateCard(this.updater);

  final AppUpdater updater;

  @override
  State<_AppUpdateCard> createState() => _AppUpdateCardState();
}

class _AppUpdateCardState extends State<_AppUpdateCard> {
  bool _busy = false;

  Future<void> _tap() async {
    final updater = widget.updater;
    if (updater.available != null) return openAppUpdate(context, updater);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final result = await updater.check(force: true);
    if (!mounted) return;
    setState(() => _busy = false);
    final message = switch (result) {
      AppUpdateResult.upToDate => 'アプリは最新です',
      AppUpdateResult.failed => '確かめられませんでした。このまま使えます',
      AppUpdateResult.available || AppUpdateResult.skipped => null,
    };
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.updater,
    builder: (context, _) {
      final release = widget.updater.available;
      return _LinkCard(
        icon: Icons.system_update_rounded,
        title: _busy
            ? '確認しています…'
            : release == null
            ? 'アプリの更新を確認'
            : '新しいバージョン（${release.version}）に更新する',
        body: [
          '今のバージョン：${widget.updater.currentVersion}',
          if (release != null && release.notes.isNotEmpty) release.notes,
        ].join('\n'),
        onTap: _busy ? () {} : _tap,
      );
    },
  );
}

/// 「あなたについて」の答えを1行に（例：65歳以上・ペットと一緒）
String _profileSummary(UserProfile p) {
  final parts = [
    ?p.age?.label,
    if (p.gender != null && p.gender != Gender.other) p.gender!.label,
    for (final n in p.needs) n.label,
  ];
  return parts.isEmpty
      ? 'まだ答えていません。答えると、あなたに合った避難のしかたと持ち物を出します'
      : parts.join('・');
}

/// 押すと別の画面を開くカード
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MonoCard(
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, color: Mono.ink),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Mono.text(17, weight: 600)),
              const SizedBox(height: 4),
              Text(body, style: Mono.text(13, color: Mono.sub, height: 1.5)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: Mono.ink),
      ],
    ),
  );
}

/// 区切りの見出し（小さな灰色の文字）
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Semantics(
        header: true,
        child: Text(text, style: Mono.text(14, weight: 600, color: Mono.sub)),
      ),
    );
  }
}

/// ON/OFF を切りかえるカード（カードのどこを押しても切りかわる）
class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MonoCard(
      onTap: () => onChanged(!value),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value ? 'ON' : 'OFF',
                  style: Mono.text(13, color: Mono.sub),
                ),
                const SizedBox(height: 4),
                Text(title, style: Mono.text(20, weight: 500)),
                const SizedBox(height: 4),
                Text(body, style: Mono.text(13, color: Mono.sub, height: 1.5)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
