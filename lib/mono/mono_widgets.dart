import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import 'mono_theme.dart';

/// やわらかいグレーのカード。[dark] なら目立つカード（選んでいるもの）：
/// 通常は黒、緊急モードは白。中の文字の色は [MonoColors.onInk]。
class MonoCard extends StatelessWidget {
  const MonoCard({
    super.key,
    required this.child,
    this.dark = false,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(24, 20, 24, 20),
    this.radius = Mono.radius,
  });

  final Widget child;
  final bool dark;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = MonoColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: dark ? BorderSide.none : BorderSide(color: c.cardEdge, width: 1.5),
    );
    return Material(
      color: dark ? c.ink : c.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 丸いボタン（白、[dark] なら黒）。押せる大きさは 56。
class MonoRoundButton extends StatelessWidget {
  const MonoRoundButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.dark = false,
    this.size = 56,
    this.caption,
  });

  final IconData icon;

  /// 読み上げ用の名前（[caption] が無ければ、画面には出さない）
  final String label;

  /// 丸の下に出す短い文字（アイコンだけでは分かりにくい人のため）
  final String? caption;
  final VoidCallback? onTap;
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = MonoColors.of(context);
    final circle = Semantics(
      button: true,
      label: label,
      child: Material(
        color: dark ? c.ink : c.button,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.42, color: dark ? c.onInk : c.ink),
          ),
        ),
      ),
    );
    final text = caption;
    if (text == null) return circle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        circle,
        const SizedBox(height: 4),
        // 読み上げは丸のほうの名前で行うので、ここは読まない
        ExcludeSemantics(
          child: Text(
            text,
            maxLines: 1,
            style: Mono.text(12, weight: 600, color: c.ink),
          ),
        ),
      ],
    );
  }
}

/// 2つから選ぶ白いピル（選んでいるほうは黒）。例：案内／地図
class MonoToggle extends StatelessWidget {
  const MonoToggle({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = MonoColors.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.button,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              selected: i == selected,
              button: true,
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? c.ink : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    labels[i],
                    style: Mono.text(
                      15,
                      weight: 500,
                      color: i == selected ? c.onInk : c.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 下のメニュー：丸いボタンを3つ並べた白いピル（選んでいるものは黒）
enum MonoTab { practice, home, settings }

class MonoNavBar extends StatelessWidget {
  const MonoNavBar({super.key, required this.current, required this.onTap});

  final MonoTab current;
  final ValueChanged<MonoTab> onTap;

  static const _items = {
    MonoTab.practice: (Icons.play_arrow_rounded, '体験'),
    MonoTab.home: (Icons.home_outlined, 'ホーム'),
    MonoTab.settings: (Icons.tune_rounded, '設定'),
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 8),
        // heightFactor: 1 にしないと、下のメニューが画面いっぱいに広がる
        child: Center(
          heightFactor: 1,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Mono.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tab in MonoTab.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: MonoRoundButton(
                      icon: _items[tab]!.$1,
                      label: _items[tab]!.$2,
                      caption: _items[tab]!.$2,
                      dark: tab == current,
                      onTap: () => onTap(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 災害を選ぶチップ（横にスクロール）。その災害の色と名前で分かるようにする。
///
/// - 選んでいるもの：その災害の色でぬり、白い文字とチェック
/// - 選んでいないもの：その災害の色をうすく敷き、その色の文字
/// 色だけに頼らず、必ず名前を書く（子どもやお年寄りにも分かりやすいように）。
class DisasterChips extends StatelessWidget {
  const DisasterChips({
    super.key,
    required this.types,
    required this.selected,
    required this.onSelect,
  });

  final List<DisasterType> types;
  final DisasterType selected;
  final ValueChanged<DisasterType> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final type in types)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _DisasterChip(
                type: type,
                selected: type == selected,
                onTap: () => onSelect(type),
              ),
            ),
        ],
      ),
    );
  }
}

class _DisasterChip extends StatelessWidget {
  const _DisasterChip({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final DisasterType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // うすい面の上の文字は、少し濃くして 4.5:1 以上にする
    final fg = selected ? Mono.white : Color.lerp(type.color, Mono.ink, 0.25)!;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? type.color
            : Color.alphaBlend(type.color.withValues(alpha: 0.10), Mono.card),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(selected ? Icons.check : type.icon, size: 20, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    type.shortLabel,
                    style: Mono.text(
                      17,
                      weight: selected ? 600 : 500,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 大きなタイトル（例：「Beacon」「設定」）
class MonoTitle extends StatelessWidget {
  const MonoTitle(this.text, {super.key, this.size = 44});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Mono.text(size, weight: 400, height: 1.05));
}

/// 小さな説明の行（アイコンつき）
class MonoNote extends StatelessWidget {
  const MonoNote(this.text, {super.key, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = MonoColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: c.sub),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Mono.text(13, color: c.sub, height: 1.5)),
        ),
      ],
    );
  }
}
