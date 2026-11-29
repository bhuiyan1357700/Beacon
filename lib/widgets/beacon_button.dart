import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// ボタンの種類（Figma「部品」のボタン）
enum BeaconButtonKind {
  /// メイン：紺
  main,

  /// サブ：白・細い枠線
  sub,

  /// 危険：赤。「今すぐ避難する」だけに使う
  danger,

  /// 安全：緑。到着など「安全」のときだけに使う
  safe,
}

/// Beacon のボタン。全部の画面でこれを使う。
///
/// - 高さは最低 48（押しやすさ）。[large] なら 64（いちばん大事なボタン）
/// - [expand] なら横いっぱい
class BeaconButton extends StatelessWidget {
  const BeaconButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = BeaconButtonKind.main,
    this.icon,
    this.large = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final BeaconButtonKind kind;
  final IconData? icon;
  final bool large;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = icon == null
        ? Text(label, textAlign: TextAlign.center)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: AppSpace.s),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );

    final minSize = Size(
      expand ? double.infinity : minTapSize,
      large ? 64 : minTapSize,
    );
    final textStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: large ? AppFontSize.title : AppFontSize.label,
      fontWeight: FontWeight.w700,
    );

    if (kind == BeaconButtonKind.sub) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: minSize,
          textStyle: textStyle,
        ),
        child: child,
      );
    }

    final color = switch (kind) {
      BeaconButtonKind.danger => AppColors.danger,
      BeaconButtonKind.safe => AppColors.safe,
      _ => AppColors.navy,
    };
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        minimumSize: minSize,
        textStyle: textStyle,
      ),
      child: child,
    );
  }
}
