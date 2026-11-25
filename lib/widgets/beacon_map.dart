import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/geo_point.dart';
import '../theme/app_colors.dart';
import 'app_icon.dart';

/// 簡易の地図：現在地・避難所のピン・ルートを、本物の緯度経度の位置関係で描く。
///
/// 道や建物は描かない。オフライン地図（MapLibre＋地図データ）ができたら
/// この部品を置き換える。呼び出す側（画面）のコードは変えなくてよいように、
/// 渡すものは「点」と「線」だけにしてある。
class BeaconMap extends StatelessWidget {
  const BeaconMap({
    super.key,
    this.position,
    this.pins = const [],
    this.route = const [],
    this.alternativeRoutes = const [],
    this.routeColor = AppColors.navy,
    this.onLocate,
  });

  /// 現在地（青い丸）
  final GeoPoint? position;

  /// 避難所のピン
  final List<GeoPoint> pins;

  /// おすすめのルート（太い線）
  final List<GeoPoint> route;

  /// 別ルート（薄い線）
  final List<List<GeoPoint>> alternativeRoutes;

  final Color routeColor;

  /// 現在地ボタンを押したとき。null ならボタンを出さない。
  final VoidCallback? onLocate;

  @override
  Widget build(BuildContext context) {
    final all = [
      ?position,
      ...pins,
      ...route,
      for (final r in alternativeRoutes) ...r,
    ];
    return ColoredBox(
      color: AppColors.mapBackground,
      child: LayoutBuilder(
        builder: (context, box) {
          final projection = _Projection.fit(all, box.biggest);
          Offset at(GeoPoint p) => projection.toScreen(p);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RoutePainter(
                    route: [for (final p in route) at(p)],
                    alternatives: [
                      for (final r in alternativeRoutes) [for (final p in r) at(p)],
                    ],
                    color: routeColor,
                  ),
                ),
              ),
              for (final pin in pins)
                Positioned(
                  left: at(pin).dx - AppIcon.shelterPin.width / 2,
                  top: at(pin).dy - AppIcon.shelterPin.height,
                  child: AppIcon.shelterPin.build(),
                ),
              if (position != null)
                Positioned(
                  left: at(position!).dx - AppIcon.currentLocation.width / 2,
                  top: at(position!).dy - AppIcon.currentLocation.height / 2,
                  child: AppIcon.currentLocation.build(),
                ),
              if (onLocate != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Semantics(
                    button: true,
                    label: '現在地',
                    child: GestureDetector(
                      onTap: onLocate,
                      child: AppIcon.locateButton.build(),
                    ),
                  ),
                ),
              const Positioned(
                left: 10,
                top: 8,
                child: Text(
                  '簡易表示',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 緯度経度 → 画面の座標。全部の点がおさまるように縮尺を決める。
class _Projection {
  _Projection(this._scale, this._offset, this._cosLat);

  factory _Projection.fit(List<GeoPoint> points, Size size) {
    if (points.isEmpty || size.isEmpty) return _Projection(1, Offset.zero, 1);
    var minLat = points.first.latitude, maxLat = minLat;
    var minLng = points.first.longitude, maxLng = minLng;
    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    final cosLat = math.cos((minLat + maxLat) / 2 * math.pi / 180);
    // 少なくとも約400m四方は見せる（点が1つでも寄りすぎないように）
    const minSpan = 0.004;
    final spanX = math.max((maxLng - minLng) * cosLat, minSpan);
    final spanY = math.max(maxLat - minLat, minSpan);
    // ピンやボタンが切れないよう、まわりに余白をとる
    const pad = 48.0;
    final scale = math.min(
      (size.width - pad * 2) / spanX,
      (size.height - pad * 2) / spanY,
    );
    final centerX = (minLng + maxLng) / 2 * cosLat;
    final centerY = (minLat + maxLat) / 2;
    final offset = Offset(
      size.width / 2 - centerX * scale,
      size.height / 2 + centerY * scale,
    );
    return _Projection(scale, offset, cosLat);
  }

  final double _scale;
  final Offset _offset;
  final double _cosLat;

  Offset toScreen(GeoPoint p) => Offset(
        _offset.dx + p.longitude * _cosLat * _scale,
        _offset.dy - p.latitude * _scale,
      );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.route,
    required this.alternatives,
    required this.color,
  });

  final List<Offset> route;
  final List<List<Offset>> alternatives;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // うすい格子（地図らしく見せるため。道ではない）
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    void line(List<Offset> pts, Paint paint) {
      if (pts.length < 2) return;
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }

    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final alt in alternatives) {
      line(alt, base..color = AppColors.textMuted.withValues(alpha: 0.6)..strokeWidth = 5);
    }
    line(route, base..color = Colors.white..strokeWidth = 10);
    line(route, base..color = color..strokeWidth = 6);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.route != route || old.alternatives != alternatives || old.color != color;
}
