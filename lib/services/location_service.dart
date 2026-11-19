import '../models/geo_point.dart';

/// 位置情報が使えるかどうか
enum LocationPermissionStatus {
  /// 使える
  granted,

  /// 拒否された（もう一度お願いできる）
  denied,

  /// 拒否された（設定アプリから許可してもらう必要がある）
  deniedForever,

  /// 端末の位置情報そのものがオフ
  serviceDisabled,
}

/// 現在地が取れないときに投げる
class LocationUnavailableException implements Exception {
  const LocationUnavailableException(this.status);

  final LocationPermissionStatus status;

  @override
  String toString() => 'LocationUnavailableException($status)';
}

/// 現在地（GPS）の取得。
///
/// 画面は `Services.location` からこれを使う。
/// 今は FakeLocationService（三宮駅付近で固定・歩くシミュレーション）が入っている。
/// 本物（geolocator を使うもの）はバックエンドが作って差し替える。
abstract interface class LocationService {
  /// 位置情報の許可をお願いする（すでに許可済みならすぐ granted を返す）
  Future<LocationPermissionStatus> requestPermission();

  /// 今の現在地。取れないときは [LocationUnavailableException]。
  Future<GeoPoint> currentPosition();

  /// 現在地が変わるたびに流れてくる。最初に今の位置が1回流れる。
  Stream<GeoPoint> watchPosition();
}
