import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/geo_point.dart';

/// 「無事です」を家族などに知らせる。サーバーは使わず、端末のアプリを開くだけ。
///
/// - SMS：データ通信が使えなくても、電話の電波があれば届くことが多い
/// - ほかのアプリ（LINE・メールなど）：端末の「共有」から選ぶ
/// - 災害用伝言ダイヤル（171）：声で残す・聞く
///
/// どれも「送る」は人が自分で押す（勝手には送らない）。
abstract interface class MessageService {
  /// SMS のアプリを、文を入れた状態で開く。開けなければ false。
  Future<bool> openSms(String body);

  /// 端末の「共有」を開く
  Future<void> share(String text);

  /// 電話をかける画面を開く（すぐにはかからない）。開けなければ false。
  Future<bool> dial(String number);
}

/// 送る文を作る
String safetyMessage({
  required bool injured,
  String? place,
  GeoPoint? location,
  bool demoLocation = false,
  bool practice = false,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final time =
      '${t.month}/${t.day} ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  return [
    if (practice) '【体験・練習です】',
    injured ? '【けがをしています】' : '【無事です】',
    injured ? 'けがをしていますが、連絡できます。' : '無事です。',
    if (place != null) 'いる場所：$place',
    if (location != null)
      '地図：https://maps.google.com/?q='
          '${location.latitude.toStringAsFixed(5)},'
          '${location.longitude.toStringAsFixed(5)}',
    // リンクのすぐ後ろに文字を続けると、リンクの一部になることがあるので次の行に
    if (location != null && demoLocation) '（デモの位置です）',
    '（$time Beacon から送信）',
  ].join('\n');
}

/// 本物：端末の SMS・共有・電話のアプリを開く
class DeviceMessageService implements MessageService {
  const DeviceMessageService();

  @override
  // queryParameters を使うと空白が「+」になる端末があるので、自分で変換する
  Future<bool> openSms(String body) =>
      _open(Uri.parse('sms:?body=${Uri.encodeComponent(body)}'));

  @override
  Future<void> share(String text) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } on Object catch (e) {
      debugPrint('共有できませんでした：$e');
    }
  }

  @override
  Future<bool> dial(String number) => _open(Uri(scheme: 'tel', path: number));

  static Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri);
    } on Object catch (e) {
      debugPrint('開けませんでした（$uri）：$e');
      return false;
    }
  }
}

/// テスト用：何も開かず、頼まれたことを覚える
class RecordingMessageService implements MessageService {
  final sms = <String>[];
  final shared = <String>[];
  final dialed = <String>[];

  @override
  Future<bool> openSms(String body) async {
    sms.add(body);
    return true;
  }

  @override
  Future<void> share(String text) async => shared.add(text);

  @override
  Future<bool> dial(String number) async {
    dialed.add(number);
    return true;
  }
}
