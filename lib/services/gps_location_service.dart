import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/geo_point.dart';
import 'location_service.dart';

/// 本物の現在地（端末の GPS）。geolocator を使う。
///
/// 電波が無くても GPS は使える（衛星からの電波なので、携帯の電波は要らない）。
///
/// Android では、Google のサービスを通さず、端末の GPS を直接使う（forceLocationManager）。
/// Google のサービスを使うと「位置情報の精度を上げますか？」という画面が毎回出るうえ、
/// ネットが無いと位置が取りにくくなるため。
class GpsLocationService implements LocationService {
  const GpsLocationService();

  /// 位置の取り方。[timeLimit] があれば、その時間で取れなければあきらめる。
  /// [distanceFilter] メートル動くごとに知らせる（歩くときは 3m）。
  static LocationSettings _settings({
    Duration? timeLimit,
    int distanceFilter = 0,
  }) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
        timeLimit: timeLimit,
        forceLocationManager: true,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
      timeLimit: timeLimit,
    );
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationPermissionStatus.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse => LocationPermissionStatus.granted,
      LocationPermission.deniedForever =>
        LocationPermissionStatus.deniedForever,
      _ => LocationPermissionStatus.denied,
    };
  }

  @override
  Future<GeoPoint> currentPosition() async {
    final status = await requestPermission();
    if (status != LocationPermissionStatus.granted) {
      throw LocationUnavailableException(status);
    }
    // 1分以内に分かった位置があれば、すぐそれを使う（画面を開くたびに待たせない）
    final recent = await Geolocator.getLastKnownPosition(
      forceAndroidLocationManager: true,
    );
    if (recent != null &&
        DateTime.now().difference(recent.timestamp) <
            const Duration(minutes: 1)) {
      return GeoPoint(recent.latitude, recent.longitude);
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: _settings(timeLimit: const Duration(seconds: 15)),
      );
      return GeoPoint(p.latitude, p.longitude);
    } on Exception {
      // 時間内に取れないとき（屋内など）は、最後に分かった位置を使う
      final last = await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: true,
      );
      if (last != null) return GeoPoint(last.latitude, last.longitude);
      throw const LocationUnavailableException(
        LocationPermissionStatus.serviceDisabled,
      );
    }
  }

  @override
  Stream<GeoPoint> watchPosition() async* {
    yield await currentPosition();
    yield* Geolocator.getPositionStream(
      locationSettings: _settings(distanceFilter: 3),
    ).map((p) => GeoPoint(p.latitude, p.longitude));
  }
}
