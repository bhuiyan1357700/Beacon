import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';

/// 出典・ライセンス（Beacon Mono）。設定から開く。
///
/// - 使っているデータ（避難所・道・地図）と文字（フォント）の出典
/// - アプリの使い方の注意（避難所やルートは目安）
/// - 使っているソフトのライセンス一覧（Flutter の画面）
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final shelterSource = ShelterRepository.usingSampleData
        ? '仮データ（実在しません）'
        : '${ShelterRepository.source ?? '神戸市「緊急避難場所・避難所一覧」'}'
              '${ShelterRepository.dataLabel == null ? '' : '（${ShelterRepository.dataLabel}）'}';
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
            const MonoTitle('出典・\nライセンス'),
            const SizedBox(height: 24),
            _Credit(
              label: '避難所',
              title: shelterSource,
              body:
                  '神戸市の中の避難所。神戸市のオープンデータを、アプリで使える形に変えて入れています'
                  '（神戸市：「このデータは著作物ではありません。2次利用が可能です。」）。\n'
                  'city.kobe.lg.jp',
            ),
            const SizedBox(height: 10),
            _Credit(
              label: '避難所（神戸市の外）',
              title:
                  '出典：国土地理院「指定緊急避難場所データ」'
                  '${ShelterRepository.nationwideDataLabel == null ? '' : '（${ShelterRepository.nationwideDataLabel}）'}',
              body:
                  '全国の指定緊急避難場所を、アプリで使える形に変えて入れています。\n'
                  '・各市町村が登録したもので、最新でない場合や、載っていない避難場所があります。'
                  '最新の情報は、その市町村に確かめてください。\n'
                  '・「指定緊急避難場所」は、災害の危険から命を守るために、すぐに避難する場所です。'
                  '洪水・地震・津波など災害の種類ごとに指定されているので、'
                  'アプリでは選んだ災害に対応している場所だけを出します。'
                  '（しばらく滞在する「指定避難所」とはちがいます）\n'
                  '・データは随時更新されます。\n'
                  'hinanmap.gsi.go.jp',
            ),
            const SizedBox(height: 10),
            const _Credit(
              label: '道（ルート計算）',
              title: '© OpenStreetMap contributors',
              body:
                  'Open Database License（ODbL）で公開されている道のデータを、'
                  'ルート計算に使える形に変えて入れています。\n'
                  'openstreetmap.org/copyright',
            ),
            const SizedBox(height: 10),
            const _Credit(
              label: '地図',
              title: '出典：国土地理院',
              body: '地理院タイル（淡色地図）を白黒にして表示しています。',
            ),
            const SizedBox(height: 10),
            const _Credit(
              label: '文字',
              title: 'BIZ UDPゴシック ・ Space Grotesk',
              body:
                  'どちらも SIL Open Font License 1.1。全文は下の「使っているソフトのライセンス」にあります。',
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Semantics(
                header: true,
                child: Text(
                  'ご注意',
                  style: Mono.text(14, weight: 600, color: Mono.sub),
                ),
              ),
            ),
            MonoCard(
              child: Text(
                '表示している避難所・距離・ルートは目安です。道がふさがっていることもあります。'
                '実際のまわりの様子と、自治体・テレビ・ラジオの情報を優先してください。',
                style: Mono.text(15, height: 1.6),
              ),
            ),
            const SizedBox(height: 10),
            MonoCard(
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Beacon',
                applicationLegalese:
                    '© OpenStreetMap contributors（ODbL）\n出典：国土地理院',
              ),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined, color: Mono.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '使っているソフトのライセンス',
                      style: Mono.text(18, weight: 500),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Mono.ink),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.label, required this.title, required this.body});

  final String label;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return MonoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Mono.text(13, color: Mono.sub)),
          const SizedBox(height: 4),
          Text(title, style: Mono.text(19, weight: 500, height: 1.4)),
          const SizedBox(height: 6),
          Text(body, style: Mono.text(13, color: Mono.sub, height: 1.6)),
        ],
      ),
    );
  }
}
