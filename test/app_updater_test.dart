// アプリの更新のお知らせのテスト（サイトの代わりに、にせのサーバーを使う）。

import 'dart:convert';
import 'dart:io';

import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/settings_screen.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/services/app_updater.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'screens/test_helpers.dart';

void main() {
  late Directory dir;
  late List<Uri> opened;
  late int requests;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('beacon_app_update_');
    opened = [];
    requests = 0;
  });
  tearDown(() {
    AppUpdater.instance = null;
    Services.useFakes();
    dir.deleteSync(recursive: true);
  });

  Map<String, dynamic> file(String version, {String? url}) => {
    'android': {
      'version': version,
      'url': url ?? 'https://example.test/download',
      'notes': '地図が見やすくなりました',
    },
  };

  AppUpdater updater(
    Object? body, {
    String current = '1.0.0',
    String platform = 'android',
    int status = 200,
    DateTime Function()? now,
    bool opens = true,
  }) => AppUpdater(
    directory: dir,
    versionUrl: 'https://example.test/version.json',
    currentVersion: current,
    platform: platform,
    now: now,
    client: MockClient((req) async {
      requests++;
      return http.Response.bytes(
        utf8.encode(body is String ? body : jsonEncode(body)),
        status,
      );
    }),
    open: (url) async {
      opened.add(url);
      return opens;
    },
  );

  test('バージョンは数として比べる', () {
    expect(isNewerVersion('1.0.1', '1.0.0'), isTrue);
    expect(isNewerVersion('1.10.0', '1.9.0'), isTrue);
    expect(isNewerVersion('1.1', '1.0.9'), isTrue);
    expect(isNewerVersion('1.0.0+5', '1.0.0'), isFalse);
    expect(isNewerVersion('1.0', '1.0.0'), isFalse);
    expect(isNewerVersion('0.9.9', '1.0.0'), isFalse);
    expect(isNewerVersion('新しい', '1.0.0'), isFalse);
  });

  test('新しいバージョンがあれば分かる。同じ・古いなら出さない', () async {
    final newer = updater(file('1.1.0'));
    expect(await newer.check(force: true), AppUpdateResult.available);
    expect(newer.notice!.version, '1.1.0');
    final same = updater(file('1.0.0'));
    expect(await same.check(force: true), AppUpdateResult.upToDate);
    expect(same.notice, isNull);
  });

  test('この端末向けがまだ無ければ（iOS など）、何も出さない', () async {
    final u = updater(file('1.1.0'), platform: 'ios');
    expect(await u.check(), AppUpdateResult.upToDate);
    expect(u.notice, isNull);
  });

  test('つながらない・こわれている・https でないときは、何も変えない', () async {
    for (final u in [
      updater(file('1.1.0'), status: 503),
      updater('<html>404</html>'),
      updater(file('abc')),
      updater(file('1.1.0', url: 'http://example.test/a.apk')),
      updater(file('1.1.0', url: 'intent://evil')),
    ]) {
      expect(await u.check(), AppUpdateResult.failed);
      expect(u.notice, isNull);
    }
  });

  test('自動で確かめるのは1日1回まで（開き直しても覚えている）', () async {
    var now = DateTime(2026, 12, 16, 9);
    expect(
      await updater(file('1.1.0'), now: () => now).check(),
      AppUpdateResult.available,
    );
    final again = updater(file('1.1.0'), now: () => now);
    expect(await again.check(), AppUpdateResult.skipped);
    expect(requests, 1);
    expect(again.notice!.version, '1.1.0', reason: '前に分かったことは出す');
    now = now.add(const Duration(hours: 25));
    expect(await again.check(), AppUpdateResult.available);
    expect(requests, 2);
  });

  test('閉じたら、もっと新しいバージョンまで出さない。更新したら消える', () async {
    final u = updater(file('1.1.0'));
    await u.check();
    await u.dismiss();
    expect(u.notice, isNull);
    expect(u.available, isNotNull, reason: '設定からはいつでも更新できる');
    expect(updater(file('1.1.0')).notice, isNull, reason: '開き直しても');

    final next = updater(file('1.2.0'));
    await next.check(force: true);
    expect(next.notice!.version, '1.2.0');
    expect(updater(file('1.2.0'), current: '1.2.0').available, isNull);
  });

  group('画面', () {
    Future<AppUpdater> ready(WidgetTester tester, {bool opens = true}) async {
      final u = AppUpdater.instance = updater(file('1.1.0'), opens: opens);
      await tester.runAsync(u.check);
      return u;
    }

    const label = '新しいバージョン（1.1.0）に更新する';

    testWidgets('ホーム：お知らせを押すと更新のページ、× で消える', (tester) async {
      await ready(tester);
      await pumpScreen(tester, const HomeScreen());
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://example.test/download')]);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('お知らせを閉じる'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text(label), findsNothing);
    });

    testWidgets('ページを開けなければ、そう伝える', (tester) async {
      await ready(tester, opens: false);
      await pumpScreen(tester, const HomeScreen());
      await tester.tap(find.text(label));
      await tester.pump();
      expect(find.textContaining('ページを開けませんでした'), findsOneWidget);
    });

    testWidgets('避難の画面には出さない', (tester) async {
      await ready(tester);
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      expect(find.textContaining('新しいバージョン'), findsNothing);
    });

    testWidgets('設定：今のバージョンと、新しくなったことが出る', (tester) async {
      await ready(tester);
      await pumpScreen(tester, const SettingsScreen());
      await tester.scrollUntilVisible(
        find.text(label),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('今のバージョン：1.0.0'), findsOneWidget);
      expect(find.textContaining('地図が見やすく'), findsOneWidget);
    });

    testWidgets('サイトの場所が決まっていないあいだは、何も出ない', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      expect(find.textContaining('新しいバージョン'), findsNothing);
    });
  });
}
