import 'package:flutter/foundation.dart';

import '../models/geo_point.dart';
import 'fakes/fake_location_service.dart';
import 'location_service.dart';

/// アプリで使う現在地：ふだんは本物の GPS、使えないときはデモ（三宮駅付近）。
///
/// - 設定の「デモモード」が ON → いつもデモ（中間報告会など、神戸にいないとき）
/// - GPS が使えない（許可されない・屋内で取れない）→ デモに切り替える
/// - 現在地が神戸市の外 → デモに切り替える（道と避難所のデータが神戸市だけのため）
///
/// デモのときは [demo] が入っていて、ナビ画面はルートを自動で歩く。
/// どちらを使っているかは [usingDemo]・理由は [demoReason] で分かる（画面に出す）。
class AppLocationService extends ChangeNotifier implements LocationService {
  AppLocationService({
    required this.gps,
    FakeLocationService? demo,
    bool forceDemo = false,
  }) : _demo = demo ?? FakeLocationService(),
       // 名前付きの引数は「_」で始められないので、ここで入れる
       // ignore: prefer_initializing_formals
       _forceDemo = forceDemo;

  final LocationService gps;
  final FakeLocationService _demo;
  bool _forceDemo;

  bool _usingDemo = false;
  String? _demoReason;

  /// デモ（三宮駅付近）を使っているか
  bool get usingDemo => _forceDemo || _usingDemo;

  /// デモを使っている理由（画面に出す文）
  String? get demoReason => _forceDemo ? 'デモモード' : _demoReason;

  /// デモを使っているときの、仮の位置情報（ナビで自動で歩くため）
  FakeLocationService? get demo => usingDemo ? _demo : null;

  /// 設定の「デモモード」
  bool get forceDemo => _forceDemo;
  set forceDemo(bool value) {
    if (_forceDemo == value) return;
    _forceDemo = value;
    notifyListeners();
  }

  /// 神戸市をおおう四角（道と避難所のデータがある範囲）
  static bool isInKobe(GeoPoint p) =>
      p.latitude >= 34.58 &&
      p.latitude <= 34.94 &&
      p.longitude >= 134.94 &&
      p.longitude <= 135.32;

  void _useDemo(String reason) {
    if (_usingDemo && _demoReason == reason) return;
    _usingDemo = true;
    _demoReason = reason;
    notifyListeners();
  }

  void _useGps() {
    if (!_usingDemo) return;
    _usingDemo = false;
    _demoReason = null;
    notifyListeners();
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    if (_forceDemo) return LocationPermissionStatus.granted;
    try {
      return await gps.requestPermission();
    } on Object {
      return LocationPermissionStatus.serviceDisabled;
    }
  }

  @override
  Future<GeoPoint> currentPosition() async {
    if (_forceDemo) return _demo.currentPosition();
    try {
      final here = await gps.currentPosition();
      if (!isInKobe(here)) {
        _useDemo('神戸市の外にいるため、デモ（三宮駅付近）で表示しています');
        return await _demo.currentPosition();
      }
      _useGps();
      return here;
    } on Object {
      _useDemo('現在地が分からないため、デモ（三宮駅付近）で表示しています');
      return _demo.currentPosition();
    }
  }

  @override
  Stream<GeoPoint> watchPosition() async* {
    final first = await currentPosition();
    if (usingDemo) {
      yield* _demo.watchPosition();
      return;
    }
    yield first;
    yield* gps.watchPosition().where(isInKobe);
  }
}
