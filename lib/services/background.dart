import 'dart:isolate';

import 'package:flutter/foundation.dart' show kIsWeb;

/// 重い計算を、画面を止めない別の処理（Isolate）で行う。
/// ブラウザ（Web 版）には Isolate が無いので、そのまま行う。
Future<T> runInBackground<T>(T Function() work) =>
    kIsWeb ? Future(work) : Isolate.run(work);
