import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/geo_point.dart';
import '../mono/mono_theme.dart';
import '../theme/app_theme.dart';
import 'app_icon.dart';

/// 地図：国土地理院の「淡色地図」の上に、現在地・避難所のピン・ルートを描く。
///
/// - 地図の絵（タイル）はネットから読み、端末に保存する。
///   一度見た場所は、電波が無くても表示できる（[BeaconMap.setUpOfflineCache]）。
/// - 一度も見ていない場所で電波が無いときは、背景だけ（ピンとルートは出る）。
/// - 中間報告会のあとで、最初から完全にオフラインで使える地図（MapLibre＋
///   アプリに入れた神戸の地図データ）に置き換える予定。画面のコードは変えなくてよいように、
///   渡すものは「点」と「線」だけにしてある。
class BeaconMap extends StatefulWidget {
  const BeaconMap({
    super.key,
    this.position,
    this.pins = const [],
    this.route = const [],
    this.alternativeRoutes = const [],
    this.blocked = const [],
    this.routeColor = AppColors.navy,
    this.onLocate,
    this.onTapPoint,
  });

  /// 現在地（青い丸）
  final GeoPoint? position;

  /// 避難所のピン
  final List<GeoPoint> pins;

  /// おすすめのルート（太い線）
  final List<GeoPoint> route;

  /// 別ルート（薄い線）
  final List<List<GeoPoint>> alternativeRoutes;

  /// 通れない場所（赤い×）
  final List<GeoPoint> blocked;

  final Color routeColor;

  /// 現在地ボタンを押したとき。null ならボタンを出さない。
  final VoidCallback? onLocate;

  /// 地図の絵を読むか。テストではネットに出ないように false にする。
  /// 地図を押した場所（場所を選ぶ画面で使う）。null なら何もしない
  final void Function(GeoPoint point)? onTapPoint;

  static bool showTiles = true;

  /// 国土地理院タイル（淡色地図）。利用には「出典：国土地理院」の表示が必要。
  /// https://maps.gsi.go.jp/development/ichiran.html
  static const tileUrl =
      'https://cyberjapandata.gsi.go.jp/xyz/pale/{z}/{x}/{y}.png';

  /// 白黒にする色の行列（明るさはそのまま、少しだけ明るく）
  /// 緊急モード（暗いテーマ）の地図：白黒を反転して、少し暗くする。
  /// 白い道は暗いグレー、黒い文字は明るいグレーになる。
  static const _grayscaleDark = <double>[
    -0.1595, -0.5364, -0.0541, 0, 214, //
    -0.1595, -0.5364, -0.0541, 0, 218, //
    -0.1595, -0.5364, -0.0541, 0, 224, //
    0, 0, 0, 1, 0,
  ];

  static const _grayscale = <double>[
    0.2126, 0.7152, 0.0722, 0, 12, //
    0.2126, 0.7152, 0.0722, 0, 12, //
    0.2126, 0.7152, 0.0722, 0, 12, //
    0, 0, 0, 1, 0,
  ];

  /// 何も無いときに映す場所（三宮駅付近）
  static const _kobe = LatLng(34.6946, 135.1955);

  /// アプリ起動時に1回呼ぶ：地図の絵を、消えない場所に1年分保存する設定。
  ///
  /// 標準の保存先は OS が勝手に消すことがあり、また「古くなった」絵は
  /// 電波が無いと表示されないため、避難アプリでは長く・消えない場所に保存する。
  static Future<void> setUpOfflineCache() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationSupportDirectory();
      BuiltInMapCachingProvider.getOrCreateInstance(
        cacheDirectory: p.join(dir.path, 'map_tiles'),
        maxCacheSize: 300 * 1024 * 1024, // 300MB まで
        overrideFreshAge: const Duration(days: 365),
      );
    } on FileSystemException {
      // 保存できなくても、地図はネットから表示できる
    }
  }

  @override
  State<BeaconMap> createState() => _BeaconMapState();
}

class _BeaconMapState extends State<BeaconMap> {
  final _controller = MapController();
  bool _ready = false;

  static LatLng _ll(GeoPoint g) => LatLng(g.latitude, g.longitude);

  /// 画面に入れたい点（ピン・ルート・現在地）
  List<LatLng> get _focus => [
    if (widget.position case final p?) _ll(p),
    ...widget.pins.map(_ll),
    ...widget.route.map(_ll),
  ];

  CameraFit? get _fit {
    final points = _focus;
    if (points.isEmpty) return null;
    // 自動で寄せるのはズーム15まで。
    // 高精細な画面では1段細かいタイル（16）を使うので、文字がちょうどよい大きさになる。
    // （国土地理院の淡色地図は 17・18 で文字がとても大きくなる）
    return CameraFit.coordinates(
      coordinates: points,
      padding: const EdgeInsets.fromLTRB(40, 56, 40, 40), // ピンが端で切れないように
      maxZoom: 15,
    );
  }

  @override
  void didUpdateWidget(BeaconMap old) {
    super.didUpdateWidget(old);
    // ピン・ルートが変わったとき（災害を切り替えた・ルートを作り直した）、
    // または現在地が初めて分かったときだけ、地図を合わせ直す。
    // 歩いて現在地が動くだけなら、利用者が動かした地図をそのままにする。
    final changed =
        !listEquals(old.pins, widget.pins) ||
        !listEquals(old.route, widget.route) ||
        (old.position == null && widget.position != null);
    final fit = _fit;
    if (changed && _ready && fit != null) _controller.fitCamera(fit);
  }

  void _locate() {
    final position = widget.position;
    if (position != null && _ready) {
      _controller.move(_ll(position), math.max(_controller.camera.zoom, 14.5));
    }
    widget.onLocate?.call();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final position = widget.position;
    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: BeaconMap._kobe,
            initialZoom: 14,
            initialCameraFit: _fit,
            onTap: widget.onTapPoint == null
                ? null
                : (_, p) => widget.onTapPoint!(GeoPoint(p.latitude, p.longitude)),
            minZoom: 5,
            maxZoom: 18,
            backgroundColor: dark
                ? const Color(0xFF1C2129)
                : AppColors.mapBackground,
            // 回転はしない（北が上のまま。迷わないように）
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () => _ready = true,
          ),
          children: [
            if (BeaconMap.showTiles)
              TileLayer(
                urlTemplate: BeaconMap.tileUrl,
                userAgentPackageName: 'jp.bbc.beacon',
                minNativeZoom: 5,
                maxNativeZoom: 18,
                // 国土地理院タイルは高解像度版が無いので、高精細な画面では
                // 1段細かいタイルを半分の大きさで並べる（文字がぼやけず、大きすぎない）
                retinaMode: RetinaMode.isHighDensity(context),
                // Beacon Mono：地図は白黒にする（ルートの赤だけが目立つように）
                tileBuilder: (context, tile, _) => ColorFiltered(
                  colorFilter: ColorFilter.matrix(
                    dark ? BeaconMap._grayscaleDark : BeaconMap._grayscale,
                  ),
                  child: tile,
                ),
              ),
            PolylineLayer(
              polylines: [
                for (final alt in widget.alternativeRoutes)
                  Polyline(
                    points: alt.map(_ll).toList(),
                    strokeWidth: 5,
                    color: AppColors.textMuted.withValues(alpha: 0.7),
                  ),
                if (widget.route.length >= 2)
                  Polyline(
                    points: widget.route.map(_ll).toList(),
                    strokeWidth: 6,
                    color: widget.routeColor,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final b in widget.blocked)
                  Marker(
                    point: _ll(b),
                    width: 32,
                    height: 32,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.cancel, size: 32, color: Mono.red),
                    ),
                  ),
                for (final pin in widget.pins)
                  Marker(
                    point: _ll(pin),
                    width: AppIcon.shelterPin.width,
                    height: AppIcon.shelterPin.height,
                    alignment: Alignment.topCenter, // ピンの先が場所を指す
                    child: AppIcon.shelterPin.build(),
                  ),
                if (position != null)
                  Marker(
                    point: _ll(position),
                    width: AppIcon.currentLocation.width,
                    height: AppIcon.currentLocation.height,
                    child: AppIcon.currentLocation.build(),
                  ),
              ],
            ),
          ],
        ),
        if (widget.onLocate != null)
          Positioned(
            right: 12,
            bottom: 28,
            child: Semantics(
              button: true,
              label: '現在地',
              child: GestureDetector(
                onTap: _locate,
                child: AppIcon.locateButton.build(),
              ),
            ),
          ),
        // 国土地理院タイルと OpenStreetMap（ルートの道）の利用条件：出典の表示
        Positioned(
          left: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s,
              vertical: AppSpace.xs,
            ),
            color: dark
                ? const Color(0xFF0E1218).withValues(alpha: 0.8)
                : Colors.white.withValues(alpha: 0.85),
            child: Text(
              '出典：国土地理院・道 © OpenStreetMap',
              style: TextStyle(
                fontSize: AppFontSize.caption,
                color: dark ? const Color(0xFFA6ADB7) : AppColors.textSub,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
