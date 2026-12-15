import 'package:flutter/material.dart';

import '../data/my_places.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/app_location_service.dart';
import '../services/area_packs.dart';
import '../widgets/area_pack_offer.dart';

/// 道のデータ（エリアパック）：入れたものの一覧・更新・削除と、よくいる場所の分を入れる。
class AreaPacksScreen extends StatefulWidget {
  const AreaPacksScreen({super.key});

  @override
  State<AreaPacksScreen> createState() => _AreaPacksScreenState();
}

class _AreaPacksScreenState extends State<AreaPacksScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    final packs = AreaPacks.instance;
    if (packs == null) return;
    setState(() => _refreshing = true);
    final ok = await packs.refreshIndex(force: true);
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('一覧を取れませんでした。ネットにつながるときに、もう一度押してください')),
      );
    }
  }

  Future<void> _update(AreaPacks packs, String code) async {
    final latest = packs.available[code];
    if (latest == null) return;
    try {
      await packs.download(latest);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('更新できませんでした。今のデータのまま使えます')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final packs = AreaPacks.instance;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Mono.side, 16, Mono.side, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: MonoRoundButton(
                icon: Icons.arrow_back,
                label: '戻る',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(height: 20),
            const MonoTitle('道の\nデータ'),
            const SizedBox(height: 10),
            Text(
              '神戸市の道は、はじめからアプリに入っています。ほかの市区町村は、'
              '必要な分だけ入れると、電波が無くても道に沿って案内できます。'
              '入れていない地域では、避難所の方角と距離で案内します。',
              style: Mono.text(14, color: Mono.sub, height: 1.6),
            ),
            const SizedBox(height: 20),
            if (packs == null)
              MonoCard(
                child: Text(
                  'この端末では、道のデータのダウンロードは使えません',
                  style: Mono.text(15, color: Mono.sub),
                ),
              )
            else
              ListenableBuilder(
                listenable: Listenable.merge([packs, MyPlaces.instance]),
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('入れてあるもの', style: Mono.text(13, color: Mono.sub)),
                    const SizedBox(height: 8),
                    MonoCard(
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '神戸市（アプリに入っています）',
                              style: Mono.text(16, weight: 500),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final p in packs.installed.values) ...[
                      const SizedBox(height: 10),
                      MonoCard(
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_outline),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.shortName,
                                    style: Mono.text(16, weight: 500),
                                  ),
                                  Text(
                                    '${p.sizeLabel} ・ ${p.generated}',
                                    style: Mono.text(13, color: Mono.sub),
                                  ),
                                ],
                              ),
                            ),
                            if (packs.hasUpdate(p.code))
                              TextButton(
                                onPressed: packs.downloading.containsKey(p.code)
                                    ? null
                                    : () => _update(packs, p.code),
                                child: Text(
                                  '更新',
                                  style: Mono.text(14, weight: 600),
                                ),
                              ),
                            IconButton(
                              tooltip: '${p.shortName}の道のデータを消す',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => packs.remove(p.code),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // よくいる場所のうち、まだ入れていない地域があるときだけ
                    if (MyPlaces.instance.places.any(
                      (pl) =>
                          !AppLocationService.isInKobe(pl.location) &&
                          packs.installedFor(pl.location) == null &&
                          packs.availableFor(pl.location) != null,
                    )) ...[
                      const SizedBox(height: 24),
                      Text('よくいる場所の地域', style: Mono.text(13, color: Mono.sub)),
                      const SizedBox(height: 8),
                      for (final place in MyPlaces.instance.places)
                        AreaPackOffer(point: place.location),
                    ],
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _refreshing ? null : _refresh,
                      icon: _refreshing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync),
                      label: Text(
                        packs.available.isEmpty ? '一覧を取る' : '一覧を新しくする',
                        style: Mono.text(15, weight: 600),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      packs.available.isEmpty
                          ? 'まだ一覧がありません（ネットにつながると取れます）'
                          : '全国 ${packs.available.length} の市区町村から選べます。'
                                '入れてある分：合計 ${(packs.installedBytes / 1e6).toStringAsFixed(1)}MB',
                      style: Mono.text(13, color: Mono.sub, height: 1.5),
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
