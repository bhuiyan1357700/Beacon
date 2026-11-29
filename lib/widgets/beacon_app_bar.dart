import 'package:flutter/material.dart';

/// ヘッダー（Figma「部品」のヘッダー）：紺色・白い太字・中央。
///
/// 色と文字の大きさは AppTheme の appBarTheme で決まる。全部の画面でこれを使う。
class BeaconAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BeaconAppBar({super.key, required this.title, this.actions});

  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: actions,
    );
  }
}
