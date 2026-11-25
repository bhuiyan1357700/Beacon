import 'package:beacon/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 画面のテスト用：スマホと同じ大きさ（412×917）で画面を表示する。
///
/// 使い方：
///   await pumpScreen(tester, const HomeScreen());
Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(412 * 3, 917 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.normal, home: screen),
  );
  await tester.pumpAndSettle();
}
