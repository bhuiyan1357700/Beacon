// 避難所データの更新のテスト（先生方のご意見：避難所の情報は変わるので、新しくできるように）。
//
// GitHub Releases の代わりに、にせのサーバー（MockClient）を使う。

import 'dart:convert';
import 'dart:io';

import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/services/shelter_updater.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'https://example.test/shelter-data/';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late Map<String, dynamic> bundled;
  final requested = <String>[];

  setUpAll(() async {
    bundled = jsonDecode(
      await rootBundle.loadString(ShelterRepository.assetPath),
    ) as Map<String, dynamic>;
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('beacon_update_');
    ShelterRepository.downloads = dir;
    await ShelterRepository.load();
    requested.clear();
  });

  tearDown(() async {
    ShelterRepository.downloads = null;
    await ShelterRepository.load();
    await dir.delete(recursive: true);
  });

  /// 神戸市のデータを1か所だけ名前を変え、作った日を [generated] にしたもの
  List<int> newKobeFile({String generated = '2099-01-01'}) {
    final data = jsonDecode(jsonEncode(bundled)) as Map<String, dynamic>;
    data['generated'] = generated;
    ((data['shelters'] as List).first as List)[1] = '新しい名前の避難所';
    return utf8.encode(jsonEncode(data));
  }

  /// にせのサーバー：manifest.json と shelters.json を返す
  ShelterDataUpdater updater(
    List<int> file, {
    String? sha,
    DateTime Function()? now,
    int status = 200,
  }) {
    final count = ShelterRepository.parse(utf8.decode(file)).length;
    final manifest = {
      'format': 1,
      'files': {
        'shelters.json': {
          'sha256': sha ?? sha256.convert(file).toString(),
          'bytes': file.length,
          'generated': (jsonDecode(utf8.decode(file)) as Map)['generated'],
          'count': count,
        },
      },
    };
    final client = MockClient((req) async {
      requested.add(req.url.pathSegments.last);
      if (status != 200) return http.Response('', status);
      return switch (req.url.pathSegments.last) {
        'manifest.json' => http.Response(jsonEncode(manifest), 200),
        'shelters.json' => http.Response.bytes(file, 200),
        _ => http.Response('', 404),
      };
    });
    return ShelterDataUpdater(
      directory: dir,
      client: client,
      manifestUrl: '${_base}manifest.json',
      now: now,
    );
  }

  test('新しいデータがあれば、ダウンロードして入れかえる', () async {
    final before = ShelterRepository.revision.value;
    final result = await updater(newKobeFile()).check();

    expect(result, ShelterUpdateResult.updated);
    expect(requested, ['manifest.json', 'shelters.json']);
    expect(ShelterRepository.generated, '2099-01-01');
    expect(
      ShelterRepository.shelters.map((s) => s.name),
      contains('新しい名前の避難所'),
    );
    expect(ShelterRepository.revision.value, greaterThan(before));
    expect(File('${dir.path}/shelters.json').existsSync(), isTrue);
  });

  test('次に開いたときも、ダウンロードした新しい方を使う', () async {
    await updater(newKobeFile()).check();
    // アプリを開き直す
    await ShelterRepository.load();
    expect(ShelterRepository.generated, '2099-01-01');
  });

  test('アプリの中のデータの方が新しければ、ダウンロードした古い方は使わない', () async {
    File('${dir.path}/shelters.json')
        .writeAsBytesSync(newKobeFile(generated: '2000-01-01'));
    await ShelterRepository.load();
    expect(ShelterRepository.generated, bundled['generated']);
    expect(
      ShelterRepository.shelters.map((s) => s.name),
      isNot(contains('新しい名前の避難所')),
    );
  });

  test('今のデータと同じか古ければ、ダウンロードしない', () async {
    final result = await updater(
      newKobeFile(generated: bundled['generated'] as String),
    ).check();
    expect(result, ShelterUpdateResult.upToDate);
    expect(requested, ['manifest.json']);
  });

  test('SHA-256 が合わなければ（こわれている）、入れかえない', () async {
    final result = await updater(newKobeFile(), sha: 'x' * 64).check();
    expect(result, ShelterUpdateResult.failed);
    expect(ShelterRepository.generated, bundled['generated']);
    expect(File('${dir.path}/shelters.json').existsSync(), isFalse);
  });

  test('ネットにつながらなければ、今のデータのまま', () async {
    final result = await updater(newKobeFile(), status: 503).check();
    expect(result, ShelterUpdateResult.failed);
    expect(ShelterRepository.generated, bundled['generated']);
  });

  test('自動で確かめるのは1日1回まで（設定のボタンなら、いつでも）', () async {
    var now = DateTime(2026, 12, 15, 9);
    final u = updater(
      newKobeFile(generated: bundled['generated'] as String),
      now: () => now,
    );
    expect(await u.check(), ShelterUpdateResult.upToDate);
    now = now.add(const Duration(hours: 3));
    expect(await u.check(), ShelterUpdateResult.skipped);
    expect(await u.check(force: true), ShelterUpdateResult.upToDate);
    now = now.add(const Duration(days: 1));
    expect(await u.check(), ShelterUpdateResult.upToDate);
    expect(u.lastChecked, now);
  });

  test('全国の分（大きいファイル）も、別の処理で確かめてから入れかえる', () async {
    await ShelterRepository.loadNationwide(reload: true);
    final bundledGz = File(ShelterRepository.nationwideAssetPath)
        .readAsBytesSync();
    final data =
        jsonDecode(utf8.decode(gzip.decode(bundledGz))) as Map<String, dynamic>;
    data['generated'] = '2099-02-02';
    final gz = gzip.encode(utf8.encode(jsonEncode(data)));
    final manifest = {
      'format': 1,
      'files': {
        'shelters_japan.json.gz': {
          'sha256': sha256.convert(gz).toString(),
          'bytes': gz.length,
          'generated': '2099-02-02',
          'count': (data['shelters'] as List).length,
        },
      },
    };
    final u = ShelterDataUpdater(
      directory: dir,
      manifestUrl: '${_base}manifest.json',
      client: MockClient(
        (req) async => req.url.pathSegments.last == 'manifest.json'
            ? http.Response(jsonEncode(manifest), 200)
            : http.Response.bytes(gz, 200),
      ),
    );
    expect(await u.check(), ShelterUpdateResult.updated);
    expect(ShelterRepository.nationwideGenerated, '2099-02-02');
    expect(ShelterRepository.nationwideCount, greaterThan(100000));
  });
}
