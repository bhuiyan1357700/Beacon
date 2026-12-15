import 'package:flutter/material.dart';

import '../data/my_places.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import 'place_edit_screen.dart';

/// よくいる場所の一覧（設定から）：足す・消す。
class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final places = MyPlaces.instance;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: places,
          builder: (context, _) => ListView(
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
              const MonoTitle('よくいる\n場所'),
              const SizedBox(height: 10),
              Text(
                '家・職場・学校などを登録すると、ホームで切り替えて、'
                'その場所の近くの避難所を見られます（全国どこでも）。'
                'このスマートフォンの中だけに保存します。',
                style: Mono.text(14, color: Mono.sub, height: 1.6),
              ),
              const SizedBox(height: 20),
              if (places.places.isEmpty)
                MonoCard(
                  child: Text(
                    'まだ登録していません',
                    style: Mono.text(16, color: Mono.sub),
                  ),
                ),
              for (final p in places.places) ...[
                MonoCard(
                  child: Row(
                    children: [
                      Icon(placeIcon(p.kind)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(p.name, style: Mono.text(18, weight: 500)),
                      ),
                      IconButton(
                        tooltip: '${p.name}を消す',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => places.remove(p.id),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              if (!places.isFull)
                Material(
                  color: Mono.ink,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PlaceEditScreen(),
                      ),
                    ),
                    child: SizedBox(
                      height: 60,
                      child: Center(
                        child: Text(
                          '＋ 場所を足す',
                          style: Mono.text(18, weight: 600, color: Mono.white),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
