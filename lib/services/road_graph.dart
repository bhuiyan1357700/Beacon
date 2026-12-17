import 'dart:io' show gzip;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/geo_point.dart';

/// 歩ける道のつながり（OpenStreetMap の神戸市の道から作ったもの）。
///
/// ファイル（assets/data/kobe_roads.bin.gz）は tools/build_road_graph.py で作る。
/// 中身の形はそのスクリプトの説明を見ること。
///
/// - 点（交差点や道の曲がり目）に番号が付いていて、[latE7]・[lngE7] が位置
/// - 点 i から行ける点は targets[offsets[i] .. offsets[i+1]]、その道の長さは lengths（10cm 単位）
///
/// 地図データ：© OpenStreetMap contributors（ODbL）
class RoadGraph {
  RoadGraph({
    required this.latE7,
    required this.lngE7,
    required this.offsets,
    required this.targets,
    required this.lengthsDm,
    bool withIndex = true,
  }) {
    // いちばん近い点を探さないとき（ルートを探すだけの別の処理）は、索引を作らない
    if (withIndex) _buildGrid();
  }

  /// gzip で圧縮されたファイルの中身から作る
  factory RoadGraph.fromGzip(List<int> compressed) {
    // 位置をそろえるため、新しいバッファにコピーしてから読む
    // ブラウザ（Web 版）には dart:io の gzip が無いので、Dart だけで書かれた方を使う
    final raw = Uint8List.fromList(
      kIsWeb
          ? GZipDecoder().decodeBytes(compressed)
          : gzip.decode(compressed),
    );
    final bytes = ByteData.sublistView(raw);
    if (String.fromCharCodes(raw.sublist(0, 4)) != 'BRG1') {
      throw const FormatException('道のデータの形がちがいます（BRG1 ではない）');
    }
    final n = bytes.getUint32(4, Endian.little);
    final m = bytes.getUint32(8, Endian.little);
    var at = 12;
    Int32List int32s(int count) {
      final list = Int32List(count);
      for (var i = 0; i < count; i++, at += 4) {
        list[i] = bytes.getInt32(at, Endian.little);
      }
      return list;
    }

    Uint32List uint32s(int count) {
      final list = Uint32List(count);
      for (var i = 0; i < count; i++, at += 4) {
        list[i] = bytes.getUint32(at, Endian.little);
      }
      return list;
    }

    final lat = int32s(n);
    final lng = int32s(n);
    final offsets = uint32s(n + 1);
    final targets = uint32s(m);
    final lengths = Uint16List(m);
    for (var i = 0; i < m; i++, at += 2) {
      lengths[i] = bytes.getUint16(at, Endian.little);
    }
    return RoadGraph(
      latE7: lat,
      lngE7: lng,
      offsets: offsets,
      targets: targets,
      lengthsDm: lengths,
    );
  }

  final Int32List latE7;
  final Int32List lngE7;
  final Uint32List offsets;
  final Uint32List targets;

  /// 道の長さ（10cm 単位）
  final Uint16List lengthsDm;

  int get nodeCount => latE7.length;
  int get edgeCount => targets.length;

  double latOf(int node) => latE7[node] / 1e7;
  double lngOf(int node) => lngE7[node] / 1e7;
  GeoPoint pointOf(int node) => GeoPoint(latOf(node), lngOf(node));

  // ---- いちばん近い点を探すための、マス目の索引 ----

  /// マスの大きさ（度）。約 110m × 90m
  static const _cell = 0.001;
  final Map<int, List<int>> _grid = {};

  static int _key(int cx, int cy) => cx * 1000003 + cy;

  void _buildGrid() {
    for (var i = 0; i < nodeCount; i++) {
      final cx = (lngOf(i) / _cell).floor();
      final cy = (latOf(i) / _cell).floor();
      (_grid[_key(cx, cy)] ??= []).add(i);
    }
  }

  /// [p] にいちばん近い点。[maxMeters] より遠ければ null。
  /// [where] があれば、それが true の点だけから探す。
  int? nearestNode(
    GeoPoint p, {
    double maxMeters = 400,
    bool Function(GeoPoint node)? where,
  }) {
    final cx = (p.longitude / _cell).floor();
    final cy = (p.latitude / _cell).floor();
    // 1マスは 90m 以上あるので、必要なだけ外側のマスまで見る
    final rings = (maxMeters / 90).ceil() + 1;
    int? best;
    var bestDist = double.infinity;
    for (var r = 0; r <= rings; r++) {
      for (var dx = -r; dx <= r; dx++) {
        for (var dy = -r; dy <= r; dy++) {
          if (dx.abs() != r && dy.abs() != r) continue; // 外周だけ
          final cell = _grid[_key(cx + dx, cy + dy)];
          if (cell == null) continue;
          for (final i in cell) {
            final node = pointOf(i);
            final d = p.distanceTo(node);
            if (d < bestDist && (where == null || where(node))) {
              bestDist = d;
              best = i;
            }
          }
        }
      }
      // ここまでに見つかった点より近い点は、もう外側には無い
      if (best != null && bestDist < r * 90) break;
    }
    return bestDist <= maxMeters ? best : null;
  }
}

/// 道の上の最短ルート（A*）。点の番号の並びを返す。つながっていなければ null。
///
/// [extraCost] があれば、道 e の長さに掛ける（別ルートを探すとき、おすすめのルートの道を
/// 少し遠回りに見せるために使う）。
/// [usable] があれば、点 from から出る道 edge のうち、true のものだけを通る。
List<int>? shortestPath(
  RoadGraph g,
  int start,
  int goal, {
  double Function(int edge)? extraCost,
  bool Function(int from, int edge)? usable,
}) {
  if (start == goal) return [start];
  final n = g.nodeCount;
  final dist = Float64List(n)..fillRange(0, n, double.infinity);
  final prev = Int32List(n)..fillRange(0, n, -1);
  final done = Uint8List(n);
  final heap = _MinHeap();

  final goalLat = g.latOf(goal);
  final goalLng = g.lngOf(goal);
  // 見込みの距離（まっすぐの距離）。道は必ずこれより長いので、最短が見つかる
  double h(int i) => _fastDistance(g.latOf(i), g.lngOf(i), goalLat, goalLng);

  dist[start] = 0;
  heap.push(start, h(start));
  while (heap.isNotEmpty) {
    final u = heap.pop();
    if (done[u] == 1) continue;
    if (u == goal) break;
    done[u] = 1;
    final du = dist[u];
    for (var e = g.offsets[u]; e < g.offsets[u + 1]; e++) {
      final v = g.targets[e];
      if (done[v] == 1) continue;
      if (usable != null && !usable(u, e)) continue;
      var w = g.lengthsDm[e] / 10;
      if (extraCost != null) w *= extraCost(e);
      final nd = du + w;
      if (nd < dist[v]) {
        dist[v] = nd;
        prev[v] = u;
        heap.push(v, nd + h(v));
      }
    }
  }
  if (prev[goal] == -1) return null;
  final path = <int>[];
  for (var at = goal; at != -1; at = prev[at]) {
    path.add(at);
    if (at == start) break;
  }
  return path.reversed.toList();
}

/// 点 u から点 v への道の番号（無ければ -1）
int edgeBetween(RoadGraph g, int u, int v) {
  for (var e = g.offsets[u]; e < g.offsets[u + 1]; e++) {
    if (g.targets[e] == v) return e;
  }
  return -1;
}

/// 近い2点の距離（メートル）。正距円筒図法の近似（数km なら十分正確・速い）。
/// 少しだけ短めに出るよう 0.999 を掛け、A* の見込みとして使えるようにしている。
double _fastDistance(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  final x =
      (lng2 - lng1) * math.pi / 180 * math.cos((lat1 + lat2) * math.pi / 360);
  final y = (lat2 - lat1) * math.pi / 180;
  return r * math.sqrt(x * x + y * y) * 0.999;
}

/// 小さい順に取り出せる箱（二分ヒープ）
class _MinHeap {
  final _items = <int>[];
  final _keys = <double>[];

  bool get isNotEmpty => _items.isNotEmpty;

  void push(int item, double key) {
    _items.add(item);
    _keys.add(key);
    var i = _items.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_keys[parent] <= _keys[i]) break;
      _swap(i, parent);
      i = parent;
    }
  }

  int pop() {
    final top = _items.first;
    final lastItem = _items.removeLast();
    final lastKey = _keys.removeLast();
    if (_items.isNotEmpty) {
      _items[0] = lastItem;
      _keys[0] = lastKey;
      var i = 0;
      while (true) {
        final l = 2 * i + 1;
        final r = l + 1;
        var smallest = i;
        if (l < _items.length && _keys[l] < _keys[smallest]) smallest = l;
        if (r < _items.length && _keys[r] < _keys[smallest]) smallest = r;
        if (smallest == i) break;
        _swap(i, smallest);
        i = smallest;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final ti = _items[a];
    _items[a] = _items[b];
    _items[b] = ti;
    final tk = _keys[a];
    _keys[a] = _keys[b];
    _keys[b] = tk;
  }
}
