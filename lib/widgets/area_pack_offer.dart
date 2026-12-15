import 'package:flutter/material.dart';

import '../models/geo_point.dart';
import '../mono/mono_theme.dart';
import '../services/app_location_service.dart';
import '../services/area_packs.dart';

/// [point] の道のデータ（エリアパック）が入っていなければ、入れることを勧めるカード。
///
/// 神戸市（アプリに入っている）・入れてある・一覧に無いときは何も出さない。
/// 押すとその場でダウンロードして、進み具合を出す。入れ終わったら [onInstalled]。
class AreaPackOffer extends StatelessWidget {
  const AreaPackOffer({
    super.key,
    required this.point,
    this.onInstalled,
    this.dark = false,
  });

  final GeoPoint point;
  final VoidCallback? onInstalled;

  /// 暗い画面（緊急モード）の上に出すか
  final bool dark;

  Future<void> _download(BuildContext context, AreaPack pack) async {
    final packs = AreaPacks.instance!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await packs.download(pack);
      messenger.showSnackBar(
        SnackBar(content: Text('${pack.shortName}の道のデータを入れました')),
      );
      onInstalled?.call();
    } on Object {
      messenger.showSnackBar(
        const SnackBar(content: Text('ダウンロードできませんでした。ネットにつながるときに、もう一度押してください')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final packs = AreaPacks.instance;
    if (packs == null || AppLocationService.isInKobe(point)) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: packs,
      builder: (context, _) {
        if (packs.installedFor(point) != null) return const SizedBox.shrink();
        final pack = packs.availableFor(point);
        if (pack == null) return const SizedBox.shrink();
        final progress = packs.downloading[pack.code];
        final ink = dark ? Mono.white : Mono.ink;
        final sub = dark ? Mono.white.withValues(alpha: 0.7) : Mono.sub;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Mono.radiusSmall),
            border: Border.all(color: ink.withValues(alpha: 0.3), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.alt_route, color: ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${pack.shortName}の道のデータ',
                      style: Mono.text(16, weight: 600, color: ink),
                    ),
                  ),
                  Text(pack.sizeLabel, style: Mono.text(13, color: sub)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '入れておくと、電波が無くても道に沿って案内できます。'
                '入れないときは、方角と距離で案内します。',
                style: Mono.text(13, color: sub, height: 1.5),
              ),
              const SizedBox(height: 12),
              if (progress != null) ...[
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 6),
                Text(
                  'ダウンロード中… ${(progress * 100).round()}%',
                  style: Mono.text(13, color: sub),
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: dark ? Mono.ink : Mono.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => _download(context, pack),
                    icon: const Icon(Icons.download),
                    label: Text(
                      '入れる（Wi-Fi がおすすめ）',
                      style: Mono.text(
                        15,
                        weight: 600,
                        color: dark ? Mono.ink : Mono.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
