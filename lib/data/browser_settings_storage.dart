// 設定の置き場所を、動いている所で選ぶ。
// ブラウザ（Web 版）ではブラウザの保存場所（localStorage）、スマートフォンではファイル。
export 'browser_settings_storage_stub.dart'
    if (dart.library.js_interop) 'browser_settings_storage_web.dart';
