import 'dart:async';

import 'package:flutter_compass/flutter_compass.dart';

/// スマートフォンが向いている方角（コンパス）。
///
/// 道のデータが無い地域のナビ（コンパスの案内）で、矢印を避難所の方へ向けるのに使う。
/// 方角は北を 0 度として時計回り（東が 90 度）。分からないときは null。
abstract interface class HeadingService {
  Stream<double?> headings();
}

/// コンパスが無い（テスト・パソコン・ブラウザ）。矢印は「北が上」で出す
class NoHeadingService implements HeadingService {
  const NoHeadingService();

  @override
  Stream<double?> headings() => Stream.value(null);
}

/// 本物：端末の磁気センサー（flutter_compass）。
/// 方角は磁北なので、日本では真北から西へ 7〜9 度ほどずれる（案内には十分な精度）。
class DeviceHeadingService implements HeadingService {
  const DeviceHeadingService();

  @override
  Stream<double?> headings() {
    final events = FlutterCompass.events;
    if (events == null) return Stream.value(null);
    return events
        .map((e) => e.heading)
        // センサーが無い・読めないときは、北が上の矢印にする
        .handleError((Object _) {});
  }
}
