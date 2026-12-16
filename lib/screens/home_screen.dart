import 'dart:async';

import 'package:flutter/material.dart';

import '../data/my_places.dart';
import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../mono/mono_nav.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../widgets/app_update_notice.dart';
import '../widgets/area_pack_offer.dart';
import '../widgets/beacon_map.dart';
import 'disaster_select_screen.dart';
import 'map_screen.dart';
import 'navigation_screen.dart';
import 'place_edit_screen.dart';

/// ホーム（Beacon Mono）。参考：World Time の一覧。
///
/// - 上：災害のアイコンを重ねた列（押すと切り替え）と、地図のボタン
/// - 大きなタイトル「Beacon」と、データの説明
/// - 近い避難所の一覧。いちばん近い避難所は黒いカード。押すと道案内
/// - 「今すぐ避難する」（赤）
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _types = [
    DisasterType.earthquake,
    DisasterType.tsunami,
    DisasterType.flood,
    DisasterType.landslide,
    DisasterType.stormSurge,
    DisasterType.fire,
    DisasterType.inlandFlood,
  ];

  DisasterType _type = DisasterType.earthquake;
  GeoPoint? _here;
  StreamSubscription<GeoPoint>? _positions;
  late final AppLifecycleListener _lifecycle;

  /// これだけ動いたら、近い避難所を出し直す（メートル）
  static const _refreshMeters = 20.0;

  /// 見ている「よくいる場所」。null なら現在地
  String? _placeId;

  SavedPlace? get _place =>
      MyPlaces.instance.places.where((p) => p.id == _placeId).firstOrNull;

  /// 近くの避難所を探す場所（選んだ「よくいる場所」か、現在地）
  GeoPoint? get _origin => _place?.location ?? _here;

  @override
  void initState() {
    super.initState();
    _follow();
    // アプリが見えないあいだは GPS を止め（電池のため）、戻ったら今の場所で出し直す。
    // （許可をたずねる画面が出ただけでは hide にならないので、くり返したずねることはない）
    _lifecycle = AppLifecycleListener(onHide: _unfollow, onShow: _follow);
    // 全国の避難所を読み終えたら、近くの避難所を出し直す
    ShelterRepository.revision.addListener(_refresh);
    MyPlaces.instance.addListener(_refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _unfollow();
    ShelterRepository.revision.removeListener(_refresh);
    MyPlaces.instance.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// 現在地を追いかける（動いたら、近い避難所も変わる）
  void _follow() {
    _unfollow();
    _positions = Services.location.watchPosition().listen(
      _moved,
      // 位置が取れないときは、一覧を出さない（前の位置があればそのまま）
      onError: (Object _) {},
    );
  }

  void _unfollow() {
    _positions?.cancel();
    _positions = null;
  }

  void _moved(GeoPoint here) {
    final last = _here;
    if (!mounted || last != null && last.distanceTo(here) < _refreshMeters) {
      return;
    }
    setState(() => _here = here);
  }

  List<ShelterMatch> get _matches {
    final here = _origin;
    if (here == null) return const [];
    return ShelterFinder(ShelterRepository.shelters)
        .nearestFor(_type, here.latitude, here.longitude, limit: 3);
  }

  Future<void> _addPlace() async {
    final added = await Navigator.of(context).push<SavedPlace?>(
      MaterialPageRoute(builder: (_) => const PlaceEditScreen()),
    );
    if (added != null && mounted) setState(() => _placeId = added.id);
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
    final location = Services.location;
    return MonoTabScaffold(
      tab: MonoTab.home,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Mono.side, 20, Mono.side, 16),
              children: [
                Row(
                  children: [
                    const Expanded(child: MonoTitle('Beacon')),
                    MonoRoundButton(
                      icon: Icons.public,
                      label: '地図',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MapScreen(disasterType: _type),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${_type.shortLabel}の避難所 ・ '
                  '${ShelterRepository.hasNationwide ? '全国' : '神戸市'} '
                  '${_thousands(ShelterRepository.shelters.length)}か所 ・ オフラインOK',
                  style: Mono.text(13, color: Mono.sub),
                ),
                const AppUpdateNotice(),
                const SizedBox(height: 16),
                // どこの近くの避難所を見るか（現在地・よくいる場所）
                _PlaceChips(
                  selectedId: _placeId,
                  onSelect: (id) => setState(() => _placeId = id),
                  onAdd: _addPlace,
                ),
                const SizedBox(height: 10),
                // 災害は、その災害の色と名前のチップで選ぶ（色と文字の両方で分かる。Kairi の提案）
                DisasterChips(
                  types: _types,
                  selected: _type,
                  onSelect: (t) => setState(() => _type = t),
                ),
                if (location case final AppLocationService app)
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) => app.usingDemo
                        ? Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: MonoNote(
                              app.demoReason ?? 'デモ（三宮駅付近）',
                              icon: Icons.near_me_outlined,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                const SizedBox(height: 20),
                // 白黒の地図：現在地と、近い避難所。押すと大きな地図の画面へ
                Semantics(
                  button: true,
                  label: '地図を大きく見る',
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MapScreen(disasterType: _type),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Mono.radius),
                      child: SizedBox(
                        height: 240,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: IgnorePointer(
                                child: BeaconMap(
                                  position: _origin,
                                  pins: [
                                    for (final m in matches) m.shelter.location,
                                  ],
                                ),
                              ),
                            ),
                            const Positioned(
                              top: 12,
                              right: 12,
                              child: MonoRoundButton(
                                icon: Icons.open_in_full,
                                label: '地図を大きく見る',
                                size: 48,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_place case final place?) ...[
                  MonoNote(
                    '${place.name}の近くの避難所です。押すと、いまいる場所から案内します',
                    icon: placeIcon(place.kind),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_origin == null)
                  MonoCard(
                    child: Text(
                      '現在地を確認しています…',
                      style: Mono.text(16, color: Mono.sub),
                    ),
                  )
                else if (matches.isEmpty)
                  MonoCard(
                    child: Text(
                      '${_type.shortLabel}に対応する避難所が近くにありません',
                      style: Mono.text(16, color: Mono.sub),
                    ),
                  ),
                for (final (i, m) in matches.indexed) ...[
                  _ShelterRow(
                    match: m,
                    type: _type,
                    dark: i == 0,
                    onTap: () => _guideTo(m),
                  ),
                  const SizedBox(height: 10),
                ],
                if (ShelterRepository.typeNoteFor(
                      _type,
                      matches.firstOrNull?.shelter,
                    )
                    case final note?) ...[
                  const SizedBox(height: 4),
                  MonoNote(note),
                ],
                // 道のデータが無い地域なら、入れることを勧める
                // （避難所の一覧を先に。いちばん近い避難所が見えなくならないように）
                if (_origin case final o?) ...[
                  const SizedBox(height: 12),
                  AreaPackOffer(point: o),
                ],
              ],
            ),
          ),
          // 「今すぐ避難する」はスクロールしなくても いつも見えるように、下に固定する
          Padding(
            padding: const EdgeInsets.fromLTRB(Mono.side, 8, Mono.side, 4),
            child: _EvacuateButton(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DisasterSelectScreen(practice: false),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 避難所の1行（参考：都市と時刻のカード）。左に「徒歩◯分」と名前、右に大きく距離。
class _ShelterRow extends StatelessWidget {
  const _ShelterRow({
    required this.match,
    required this.type,
    required this.dark,
    required this.onTap,
  });

  final ShelterMatch match;
  final DisasterType type;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Mono.white : Mono.ink;
    final sub = dark ? Mono.faint : Mono.sub;
    final meters = match.distanceMeters;
    final (number, unit) = meters < 1000
        ? ('${meters.round()}', 'm')
        : ((meters / 1000).toStringAsFixed(1), 'km');
    // 注意して使う避難所（神戸市データの「△」）は、理由を名前の下に書く
    final caution = match.caution
        ? (match.shelter.note.isEmpty
              ? '${type.shortLabel}のときは注意して利用してください'
              : match.shelter.note)
        : null;
    final row = Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dark
                    ? 'いちばん近い ・ ${formatWalkTime(meters)}'
                    : formatWalkTime(meters),
                style: Mono.text(13, color: sub),
              ),
              const SizedBox(height: 4),
              Text(
                match.shelter.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Mono.text(17, weight: 500, color: fg),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // 距離はカードの右端にそろえる（文字が大きいときは小さくなる）
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (match.caution)
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: Mono.red,
                )
              else
                const SizedBox(height: 18),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: number,
                        style: Mono.text(40, weight: 500, color: fg, height: 1),
                      ),
                      TextSpan(
                        text: unit,
                        style: Mono.text(18, weight: 500, color: fg),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return MonoCard(
      dark: dark,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(24, 18, 20, 18),
      child: caution == null
          ? row
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                row,
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: dark ? Mono.white : Mono.red,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        caution,
                        style: Mono.text(13, color: fg, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// 「今すぐ避難する」：赤いピル（このアプリで赤い面はこれだけ）
class _EvacuateButton extends StatelessWidget {
  const _EvacuateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Mono.red,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.directions_run, color: Mono.white),
              const SizedBox(width: 10),
              Text(
                '今すぐ避難する',
                style: Mono.text(19, weight: 600, color: Mono.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「現在地」と、よくいる場所のチップ（横にスクロール）。最後に「＋ 場所」
class _PlaceChips extends StatelessWidget {
  const _PlaceChips({
    required this.selectedId,
    required this.onSelect,
    required this.onAdd,
  });

  final String? selectedId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;

  Widget _chip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Mono.ink : Mono.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: selected ? Mono.white : Mono.ink),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Mono.text(
                    15,
                    weight: 500,
                    color: selected ? Mono.white : Mono.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final places = MyPlaces.instance.places;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(
            icon: Icons.near_me_outlined,
            label: '現在地',
            selected: selectedId == null,
            onTap: () => onSelect(null),
          ),
          for (final p in places)
            _chip(
              icon: placeIcon(p.kind),
              label: p.name,
              selected: selectedId == p.id,
              onTap: () => onSelect(p.id),
            ),
          if (!MyPlaces.instance.isFull)
            _chip(
              icon: Icons.add,
              label: places.isEmpty ? '家や職場を登録' : '場所',
              selected: false,
              onTap: onAdd,
            ),
        ],
      ),
    );
  }
}

/// 数を「115,982」の形にする
String _thousands(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
