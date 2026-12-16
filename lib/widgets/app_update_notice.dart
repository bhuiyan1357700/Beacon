import 'package:flutter/material.dart';

import '../mono/mono_theme.dart';
import '../services/app_updater.dart';

/// 更新のページを開く。開けなければ、そのことを知らせる
Future<void> openAppUpdate(BuildContext context, AppUpdater updater) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await updater.openUpdatePage()) {
    messenger.showSnackBar(
      const SnackBar(content: Text('ページを開けませんでした。ネットにつながるときに、もう一度押してください')),
    );
  }
}

/// ホームに出す「新しいバージョンがあります」の細いお知らせ。
/// 無いとき・閉じたときは何も出さない。避難の画面には置かないこと。
class AppUpdateNotice extends StatelessWidget {
  const AppUpdateNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final updater = AppUpdater.instance;
    if (updater == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        final release = updater.notice;
        if (release == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: Mono.white,
            borderRadius: BorderRadius.circular(Mono.radiusSmall),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => openAppUpdate(context, updater),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.system_update_rounded,
                                size: 20,
                                color: Mono.ink,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '新しいバージョン（${release.version}）に更新する',
                                  style: Mono.text(
                                    14,
                                    weight: 600,
                                    color: Mono.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'お知らせを閉じる',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: Mono.ink,
                  onPressed: updater.dismiss,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
