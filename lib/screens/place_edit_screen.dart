import 'package:flutter/material.dart';

import '../data/my_places.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import '../widgets/beacon_map.dart';

/// 種類ごとのアイコン
IconData placeIcon(PlaceKind kind) => switch (kind) {
  PlaceKind.home => Icons.home_outlined,
  PlaceKind.work => Icons.work_outline,
  PlaceKind.school => Icons.school_outlined,
  PlaceKind.family => Icons.family_restroom,
  PlaceKind.other => Icons.place_outlined,
};

/// よくいる場所を足す：種類と名前を選び、地図を押して場所を決める。
///
/// 住所の検索はしない（電波が無くても使えるように）。地図を押すか、「いまいる場所」を使う。
/// 保存すると、足した場所を返して閉じる。
class PlaceEditScreen extends StatefulWidget {
  const PlaceEditScreen({super.key});

  @override
  State<PlaceEditScreen> createState() => _PlaceEditScreenState();
}

class _PlaceEditScreenState extends State<PlaceEditScreen> {
  final _name = TextEditingController();
  PlaceKind _kind = PlaceKind.home;
  GeoPoint? _here;
  GeoPoint? _picked;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    try {
      final here = await Services.location.currentPosition();
      if (mounted) setState(() => _here = here);
    } on LocationUnavailableException {
      // 現在地が分からなくても、地図を押せば選べる
    }
  }

  void _save() {
    final at = _picked;
    if (at == null) return;
    final place = MyPlaces.instance.add(
      name: _name.text,
      kind: _kind,
      location: at,
    );
    Navigator.of(context).pop(place);
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Mono.side, 16, Mono.side, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: MonoRoundButton(
                icon: Icons.arrow_back,
                label: '戻る',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(height: 20),
            const MonoTitle('場所を\n足す'),
            const SizedBox(height: 20),
            Text('種類', style: Mono.text(13, color: Mono.sub)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in PlaceKind.values)
                  ChoiceChip(
                    avatar: Icon(placeIcon(k), size: 18),
                    label: Text(k.label, style: Mono.text(15, weight: 500)),
                    selected: _kind == k,
                    // アイコンがあるので、チェックの印は出さない（重なって見えるため）
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: '名前（なくてもよい）',
                hintText: '例：${_kind.label}、おばあちゃんの家',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              picked == null ? '地図を押して、場所を決めてください' : '場所を決めました（押し直すと変えられます）',
              style: Mono.text(14, weight: 600),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(Mono.radius),
              child: SizedBox(
                height: 320,
                child: BeaconMap(
                  position: _here,
                  pins: [?picked],
                  onTapPoint: (p) => setState(() => _picked = p),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_here != null)
              OutlinedButton.icon(
                onPressed: () => setState(() => _picked = _here),
                icon: const Icon(Icons.my_location),
                label: Text('いまいる場所にする', style: Mono.text(15, weight: 600)),
              ),
            const SizedBox(height: 20),
            Material(
              color: picked == null ? Mono.faint : Mono.ink,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: picked == null ? null : _save,
                child: SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      '保存する',
                      style: Mono.text(18, weight: 600, color: Mono.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
