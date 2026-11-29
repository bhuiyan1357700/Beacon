import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import '../theme/app_theme.dart';

/// 災害のボタン（Figma「部品」の災害タイル）。
///
/// 白い面に、災害の色のアイコン・名前（太字・左下）・補足。枠線と影は付けない。
/// 色だけに頼らないよう、必ず名前の文字とアイコンを出す。
/// - [DisasterTile.new]：大きい（まずやることの一言つき）
/// - [DisasterTile.small]：小さい（アイコンと名前を横に並べる）
/// - [onTap] が null なら押せない（うすく表示する）
class DisasterTile extends StatelessWidget {
  const DisasterTile({
    super.key,
    required this.type,
    required this.detail,
    this.hint,
    this.onTap,
  }) : _small = false;

  const DisasterTile.small({
    super.key,
    required this.type,
    required this.detail,
    this.onTap,
  }) : hint = null,
       _small = true;

  final DisasterType type;

  /// 補足（例：「433か所」「神戸市の指定なし」）
  final String detail;

  /// まずやることの一言（大きいときだけ）
  final String? hint;

  final VoidCallback? onTap;
  final bool _small;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final name = Text(
      type.shortLabel,
      style: TextStyle(
        fontSize: _small ? AppFontSize.label : AppFontSize.title,
        fontWeight: FontWeight.w700,
        color: AppColors.text,
      ),
    );
    final detailText = Text(
      detail,
      style: const TextStyle(
        fontSize: AppFontSize.caption,
        color: AppColors.textMuted,
      ),
    );

    final content = _small
        ? Row(
            children: [
              Icon(type.icon, color: type.color, size: 24),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [name, detailText],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(type.icon, color: type.color, size: 32),
                  const Spacer(),
                  Flexible(child: detailText),
                ],
              ),
              const SizedBox(height: AppSpace.l),
              name,
              if (hint case final h?) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  h,
                  style: const TextStyle(
                    fontSize: AppFontSize.caption,
                    height: 1.4,
                    color: AppColors.textSub,
                  ),
                ),
              ],
            ],
          );

    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: _small
                    ? const EdgeInsets.symmetric(
                        horizontal: AppSpace.l,
                        vertical: AppSpace.m,
                      )
                    : const EdgeInsets.all(AppSpace.l),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
