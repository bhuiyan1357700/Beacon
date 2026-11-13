// ホーム画面のテスト
//
// 「skip: true」が付いているテストは、Figma（v2）のデザイン通りに作ったら
// 通るはずのテスト＝ゴールです。画面を作ったら skip を消して、
// flutter test が通るか確認してください。

import 'package:beacon/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  // ---- 今すでに通るテスト ----

  testWidgets('上に「Beacon」と表示される', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.text('Beacon'), findsOneWidget);
  });

  testWidgets('「地震」を選べる', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.text('地震'), findsWidgets);
  });

  // ---- ゴール（デザイン v2 を作ったら skip を消す） ----

  testWidgets('オフライン準備OKの表示がある', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.textContaining('オフライン準備OK'), findsOneWidget);
  }, skip: true);

  testWidgets('最寄りの避難所カードと「ここまで案内」ボタンがある', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.textContaining('最寄りの避難所'), findsOneWidget);
    expect(find.text('ここまで案内'), findsOneWidget);
  }, skip: true);

  testWidgets('「今すぐ避難する」ボタンがある', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.text('今すぐ避難する'), findsOneWidget);
  }, skip: true);

  testWidgets('下メニューに ホーム・体験・設定 がある', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final label in ['ホーム', '体験', '設定']) {
      expect(find.text(label), findsOneWidget);
    }
  }, skip: true);

  testWidgets('「今すぐ避難する」を押すと災害を選ぶ画面になる', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    await tester.tap(find.text('今すぐ避難する'));
    await tester.pumpAndSettle();
    expect(find.text('災害を選ぶ'), findsOneWidget);
  }, skip: true);
}
