import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../widgets/beacon_map.dart';
import 'navigation_screen.dart';

/// 地図（Beacon Mono）。参考：World Time の地図の画面。
///
/// - 白黒の地図に、その災害に対応した近くの避難所
/// - 下に、いちばん近い避難所の黒いカード（押すと道案内）
/// - いちばん下に、災害の目盛り（参考の「UTC −1・0・+1」のように左右に並べる）
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.disasterType});

  final DisasterType disasterType;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late DisasterType _type = widget.disasterType;
  GeoPoint? _here;

  @override
  void initState() {
    super.initState();
    _locate();
    ShelterRepository.revision.addListener(_refresh);
  }

  @override
  void dispose() {
    ShelterRepository.revision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _locate() async {
    try {
      final here = await Services.location.currentPosition();
      if (mounted) setState(() => _here = here);
    } on LocationUnavailableException {
      // 位置が取れないときは、避難所だけ
    }
  }

  List<ShelterMatch> get _matches {
    final here = _here;
    if (here == null) return const [];
    return ShelterFinder(ShelterRepository.shelters)
        .nearestFor(_type, here.latitude, here.longitude, limit: 8);
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    final nearest = matches.isEmpty ? null : matches.first;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Mono.side, 12, Mono.side, 0),
              child: Row(
                children: [
                  MonoRoundButton(
                    icon: Icons.arrow_back,
                    label: '戻る',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  MonoRoundButton(
                    icon: Icons.my_location,
                    label: '現在地',
                    onTap: _locate,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Mono.side, 20, Mono.side, 16),
              child: MonoTitle('${_type.shortLabel}の避難所', size: 36),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: BeaconMap(
                      position: _here,
                      pins: [for (final m in matches) m.shelter.location],
                    ),
                  ),
                  if (nearest != null)
                    Positioned(
                      left: Mono.side,
                      right: Mono.side,
                      bottom: 40,
                      child: _NearestCard(
                        match: nearest,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => NavigationScreen(
                              match: nearest,
                              disasterType: _type,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _DisasterRuler(
              selected: _type,
              onSelect: (t) => setState(() => _type = t),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearestCard extends StatelessWidget {
  const _NearestCard({required this.match, required this.onTap});

  final ShelterMatch match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = match.distanceMeters;
    final (number, unit) = m < 1000
        ? ('${m.round()}', 'm')
        : ((m / 1000).toStringAsFixed(1), 'km');
    return MonoCard(
      dark: true,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'いちばん近い ・ ${formatWalkTime(m)}',
                  style: Mono.text(13, color: Mono.faint),
                ),
                const SizedBox(height: 4),
                Text(
                  match.shelter.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Mono.text(17, weight: 500, color: Mono.white),
                ),
              ],
            ),
          ),
          // 数字はカードの右端にそろえる（入りきらなければ小さくする）
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: number,
                      style: Mono.text(44, weight: 500, color: Mono.white),
                    ),
                    TextSpan(
                      text: unit,
                      style: Mono.text(18, weight: 500, color: Mono.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 災害の目盛り：横に並べ、選んでいるものを太く。上に細い目盛りの線。
class _DisasterRuler extends StatelessWidget {
  const _DisasterRuler({required this.selected, required this.onSelect});

  final DisasterType selected;
  final ValueChanged<DisasterType> onSelect;

  @override
  Widget build(BuildContext context) {
    final types = [
      for (final t in DisasterType.displayOrder)
        if (ShelterRepository.shelters.any((s) => s.supports(t))) t,
    ];
    return SizedBox(
      // 文字の大きさに合わせて高さを変える（大きい文字でも はみ出さない）
      height: 52 + MediaQuery.textScalerOf(context).scale(15) * 1.5,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Mono.side),
        children: [
          for (final t in types)
            Semantics(
              button: true,
              selected: t == selected,
              child: GestureDetector(
                onTap: () => onSelect(t),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  // 幅は文字に合わせる（大きい文字でも折り返さない）
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      Container(
                        width: 1,
                        height: t == selected ? 22 : 12,
                        color: t == selected ? t.color : Mono.faint,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        t.shortLabel,
                        style: Mono.text(
                          15,
                          weight: t == selected ? 600 : 400,
                          color: t == selected
                              ? Color.lerp(t.color, Mono.ink, 0.25)
                              : Mono.sub,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
