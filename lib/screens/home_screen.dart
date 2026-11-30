import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_theme.dart';
import '../widgets/beacon_app_bar.dart';
import '../widgets/beacon_button.dart';
import '../widgets/beacon_map.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/notice_box.dart';
import '../widgets/shelter_card.dart';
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
      borderRadius: BorderRadius.circular(AppRadius.largeCard),
      child: BeaconMap(
        position: _here,
        pins: [for (final m in matches) m.shelter.location],
        onLocate: _locate,
      ),
    );
    return Scaffold(
      appBar: const BeaconAppBar(title: 'Beacon'),
      bottomNavigationBar: const BeaconBottomNav(current: AppTab.home),
      // 地図は最大400の高さで、入りきらない分だけ小さくする。
      // 「今すぐ避難する」がいつも画面の中に見えるように。
      // 小さい画面や、文字を大きくしているときはスクロールにする。
      body: LayoutBuilder(
        builder: (context, box) {
          final bigText = MediaQuery.textScalerOf(context).scale(1) > 1.2;
          final roomy = box.maxHeight >= 560 && !bigText;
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
          const padding = EdgeInsets.fromLTRB(
            AppSpace.screen,
            AppSpace.m,
            AppSpace.screen,
            AppSpace.l,
          );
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

  List<Widget> _content(List<ShelterMatch> matches, Widget map) {
    final m = matches.isEmpty ? null : matches.first;
    final typeNote = ShelterRepository.typeNote(_type);
    return [
      const _OfflineStatus(),
      // デモ（三宮駅付近）の現在地を使っているときは、そう書く
      if (Services.location case final AppLocationService location)
        ListenableBuilder(
          listenable: location,
          builder: (context, _) => location.usingDemo
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpace.m),
                  child: NoticeBox.info(
                    location.demoReason ?? 'デモ（三宮駅付近）で表示しています',
                  ),
                )
              : const SizedBox.shrink(),
        ),
      const SizedBox(height: AppSpace.l),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final type in [
              ..._quickTypes,
              if (!_quickTypes.contains(_type)) _type,
            ])
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s),
                child: _TypeChip(
                  label: type.shortLabel,
                  color: type.color,
                  selected: type == _type,
                  onTap: () => setState(() => _type = type),
                ),
              ),
            _TypeChip(
              label: 'その他',
              color: AppColors.textSub,
              selected: false,
              trailing: Icons.expand_more,
              onTap: _pickOtherType,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.l),
      map,
      const SizedBox(height: AppSpace.l),
      ShelterCard(
        heading: '最寄りの避難所（${_type.shortLabel}）',
        name:
            m?.shelter.name ??
            (_here == null ? '現在地を確認しています…' : '対応する避難所が見つかりません'),
        distanceMeters: m?.distanceMeters,
        actionLabel: m == null ? null : 'ここまで案内',
        onAction: m == null ? null : () => _guideTo(m),
        children: [
          if (m != null && m.caution)
            NoticeBox.caution(
              m.shelter.note.isEmpty
                  ? '${_type.shortLabel}のときは注意して利用してください'
                  : m.shelter.note,
            ),
          if (typeNote != null) NoticeBox.info(typeNote),
        ],
      ),
      const SizedBox(height: AppSpace.xl),
      BeaconButton(
        label: '今すぐ避難する',
        kind: BeaconButtonKind.danger,
        large: true,
        expand: true,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const DisasterSelectScreen(practice: false),
          ),
        ),
      ),
    ];
  }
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
      spacing: AppSpace.m,
      runSpacing: AppSpace.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.safeBackground,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.s,
              AppSpace.xs,
              AppSpace.m,
              AppSpace.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check, size: 16, color: AppColors.safe),
                SizedBox(width: AppSpace.xs),
                Text(
                  'オフライン準備OK',
                  style: TextStyle(
                    color: AppColors.safe,
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(
            color: AppColors.textSub,
            fontSize: AppFontSize.caption,
          ),
        ),
      ],
    );
  }
}

/// 災害の種類のチップ。選んでいるときは、その災害の色でぬり、チェックを付ける
/// （色だけに頼らない）。高さは 48（押しやすさ）。
class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    // 枠線は付けない。選んでいないときは、その災害の色をうすく敷く
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    );
    final fg = selected ? Colors.white : color;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? color
            : Color.alphaBlend(color.withValues(alpha: 0.06), Colors.white),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minTapSize),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Icons.check, size: 18, color: fg),
                    const SizedBox(width: AppSpace.xs),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: AppFontSize.label,
                      color: fg,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: AppSpace.xs),
                    Icon(trailing, size: 18, color: fg),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
