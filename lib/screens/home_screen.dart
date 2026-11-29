import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_colors.dart';
import '../widgets/beacon_map.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/notice_box.dart';
import 'disaster_select_screen.dart';
import 'navigation_screen.dart';

/// ホーム画面（通常モード）。Figma「ホーム v2」。
///
/// - オフライン準備OKの表示
/// - 災害の種類を選ぶと、その災害に対応した避難所だけを地図と下のカードに出す
/// - 最寄りの避難所カード＋「ここまで案内」→ ナビ画面
/// - 「今すぐ避難する」→ 災害を選ぶ画面
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// ボタンとして見せる災害（残りは「その他」の中）
  static const _quickTypes = [
    DisasterType.earthquake,
    DisasterType.tsunami,
    DisasterType.flood,
    DisasterType.landslide,
  ];

  DisasterType _type = DisasterType.earthquake;
  GeoPoint? _here;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    try {
      final here = await Services.location.currentPosition();
      if (mounted) setState(() => _here = here);
    } on LocationUnavailableException {
      // 位置が取れないときは地図に避難所だけ出す
    }
  }

  List<ShelterMatch> get _matches {
    final here = _here;
    if (here == null) return const [];
    return ShelterFinder(ShelterRepository.shelters)
        .nearestFor(_type, here.latitude, here.longitude, limit: 10);
  }

  Future<void> _pickOtherType() async {
    final picked = await showModalBottomSheet<DisasterType>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final type in DisasterType.displayOrder)
              if (!_quickTypes.contains(type))
                ListTile(
                  leading: Icon(type.icon, color: type.color),
                  title: Text(type.label),
                  onTap: () => Navigator.of(context).pop(type),
                ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _type = picked);
  }

  void _guideTo(ShelterMatch match) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NavigationScreen(match: match, disasterType: _type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BeaconMap(
        position: _here,
        pins: [for (final m in matches) m.shelter.location],
        onLocate: _locate,
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Beacon')),
      bottomNavigationBar: const BeaconBottomNav(current: AppTab.home),
      // 地図は最大400の高さで、入りきらない分だけ小さくする。
      // 「今すぐ避難する」がいつも画面の中に見えるように。
      // とても小さい画面ではスクロールにする。
      body: LayoutBuilder(
        builder: (context, box) {
          final roomy = box.maxHeight >= 560;
          final children = _content(
            matches,
            roomy
                ? Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 400),
                      child: map,
                    ),
                  )
                : SizedBox(height: 260, child: map),
          );
          const padding = EdgeInsets.fromLTRB(16, 12, 16, 16);
          return roomy
              ? Padding(
                  padding: padding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                )
              : ListView(padding: padding, children: children);
        },
      ),
    );
  }

  List<Widget> _content(List<ShelterMatch> matches, Widget map) => [
    const _OfflineStatus(),
    const SizedBox(height: 17),
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final type in [
            ..._quickTypes,
            if (!_quickTypes.contains(_type)) _type,
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _TypeChip(
                label: type.shortLabel,
                color: type.color,
                selected: type == _type,
                onTap: () => setState(() => _type = type),
              ),
            ),
          _TypeChip(
            label: 'その他 ›',
            color: AppColors.textSub,
            selected: false,
            onTap: _pickOtherType,
          ),
        ],
      ),
    ),
    const SizedBox(height: 18),
    map,
    const SizedBox(height: 16),
    _NearestCard(
      type: _type,
      match: matches.isEmpty ? null : matches.first,
      onGuide: _guideTo,
    ),
    const SizedBox(height: 24),
    SizedBox(
      height: 64,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.danger,
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const DisasterSelectScreen(practice: false),
          ),
        ),
        child: const Text('今すぐ避難する'),
      ),
    ),
  ];
}

/// 「オフライン準備OK」と、データの地域・日付
class _OfflineStatus extends StatelessWidget {
  const _OfflineStatus();

  @override
  Widget build(BuildContext context) {
    final label = ShelterRepository.dataLabel;
    final detail = ShelterRepository.usingSampleData
        ? '神戸市 ・ 仮データ'
        : '神戸市 ・ ${ShelterRepository.shelters.length}か所'
              '${label == null ? '' : ' ・ $label'}';
    return Wrap(
      spacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.safeBackground,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(8, 5, 12, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check, size: 16, color: AppColors.safe),
                SizedBox(width: 4),
                Text(
                  'オフライン準備OK',
                  style: TextStyle(
                    color: AppColors.safe,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(color: AppColors.textSub, fontSize: 12),
        ),
      ],
    );
  }
}

/// 災害の種類のボタン（選ぶとその災害の色でぬられる）
class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 枠線は付けない。選んでいないときは、その災害の色をうすく敷く
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
    );
    return Material(
      color: selected
          ? color
          : Color.alphaBlend(color.withValues(alpha: 0.08), Colors.white),
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: selected ? Colors.white : color,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// 最寄りの避難所カード＋「ここまで案内」
class _NearestCard extends StatelessWidget {
  const _NearestCard({
    required this.type,
    required this.match,
    required this.onGuide,
  });

  final DisasterType type;
  final ShelterMatch? match;
  final void Function(ShelterMatch) onGuide;

  @override
  Widget build(BuildContext context) {
    final m = match;
    final typeNote = ShelterRepository.typeNote(type);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _summary(m),
          if (m != null && m.caution) ...[
            const SizedBox(height: 10),
            NoticeBox.caution(
              m.shelter.note.isEmpty
                  ? '${type.shortLabel}のときは注意して利用してください'
                  : m.shelter.note,
            ),
          ],
          if (typeNote != null) ...[
            const SizedBox(height: 10),
            NoticeBox.info(typeNote),
          ],
        ],
      ),
    );
  }

  Widget _summary(ShelterMatch? m) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '最寄りの避難所（${type.shortLabel}）',
                style: const TextStyle(color: AppColors.textSub, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                m?.shelter.name ?? '対応する避難所が見つかりません',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (m != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${formatDistance(m.distanceMeters)} ・ '
                  '${formatWalkTime(m.distanceMeters)}',
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (m != null) ...[
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => onGuide(m),
            child: const Text('ここまで案内'),
          ),
        ],
      ],
    );
  }
}
