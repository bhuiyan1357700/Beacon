import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// はじめて起動したかどうか（位置情報をお願いする「スタート画面」を出すか）。
///
/// 端末に小さな目印のファイルを置くだけ。アプリのデータを消すと、また出る。
/// （中間報告会でスタート画面を見せたいときは、アプリのデータを消してから起動する）
class FirstLaunch {
  FirstLaunch._();

  /// 端末に覚えるか。テストではファイルを使わないように false にする。
  static bool remember = true;

  static Future<File?> _marker() async {
    if (kIsWeb || !remember) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      return File(p.join(dir.path, 'onboarded'));
    } on Object {
      return null;
    }
  }

  /// まだスタート画面を終えていないか
  static Future<bool> isFirstLaunch() async {
    final file = await _marker();
    if (file == null) return false;
    try {
      return !await file.exists();
    } on FileSystemException {
      return false;
    }
  }

  /// スタート画面を終えたことを覚える
  static Future<void> markDone() async {
    final file = await _marker();
    if (file == null) return;
    try {
      await file.create(recursive: true);
    } on FileSystemException {
      // 覚えられなくても、次の起動でもう一度出るだけ
    }
  }
}
