import 'package:flutter/material.dart';

import '../models/disaster_type.dart';

/// Kairi のデザイン（disaster_choose）の色と部品。
///
/// スタート画面と緊急モード画面は、Kairi のデザインをそのまま使う。
/// そのため、この2画面だけは AppTheme ではなく、ここの色を使う。
/// Kairi のアプリと同じ見た目（Flutter の標準のテーマ・標準のフォント）。
/// アプリ全体のテーマ（AppTheme）がこの2画面に入らないように、画面ごとに包む。
final kairiTheme = ThemeData(useMaterial3: true);

class KairiColors {
  KairiColors._();

  static const darkNavy = Color(0xFF1B2432);
  static const dialogSurface = Color(0xBDD5D8DC);
  static const grayButton = Color(0xFF9EA3AA);
  static const orangeTop = Color(0xFFF8AB37);
  static const orangeBottom = Color(0xFFF39826);
  static const pageBackground = Color(0xFFF5F6F8);
  static const mapBackground = Color(0xFFDCE3EC);
  static const textDark = Color(0xFF111111);
  static const textMuted = Color(0xFF666666);
}

/// 災害ごとの色と文（Kairi の DisasterConfig）
class DisasterConfig {
  const DisasterConfig({
    required this.name,
    required this.themeColor,
    required this.lightBgColor,
    required this.subTitle,
    required this.actionGuide,
  });

  final String name;
  final Color themeColor;
  final Color lightBgColor;

  /// 想定する警報（体験のときにヘッダーに出す）
  final String subTitle;

  /// 今やること
  final String actionGuide;

  static DisasterConfig fromType(DisasterType type) => switch (type) {
    DisasterType.earthquake => const DisasterConfig(
      name: '地震',
      themeColor: Color(0xFFE05A00),
      lightBgColor: Color(0xFFFFEFE5),
      subTitle: '震度6強・神戸市中央区',
      actionGuide: 'まず身を守ってください。揺れが収まったら避難所へ向かいましょう。',
    ),
    DisasterType.tsunami => const DisasterConfig(
      name: '津波',
      themeColor: Color(0xFF154896),
      lightBgColor: Color(0xFFE8F0FE),
      subTitle: '大津波警報・神戸市中央区',
      actionGuide: '海岸や川から離れ、ただちに高い場所や津波避難ビルへ逃げてください。',
    ),
    DisasterType.flood => const DisasterConfig(
      name: '洪水',
      themeColor: Color(0xFF1B6EC2),
      lightBgColor: Color(0xFFE6F2FF),
      subTitle: '氾濫危険情報・神戸市中央区',
      actionGuide: '川の様子を見に行かず、浸水する前に安全な避難所へ移動してください。',
    ),
    DisasterType.landslide => const DisasterConfig(
      name: '土砂災害',
      themeColor: Color(0xFF804F21),
      lightBgColor: Color(0xFFF5EFEA),
      subTitle: '土砂災害警戒情報・神戸市中央区',
      actionGuide: '山や崖の近くから離れ、早めに安全な避難所へ移動してください。',
    ),
    DisasterType.stormSurge => const DisasterConfig(
      name: '高潮',
      themeColor: Color(0xFF0E8388),
      lightBgColor: Color(0xFFE5F5F6),
      subTitle: '高潮警報・神戸市中央区',
      actionGuide: '海抜の低い場所や地下から離れ、建物の高い階や避難所へ移動してください。',
    ),
    DisasterType.fire => const DisasterConfig(
      name: '火事',
      themeColor: Color(0xFFB81D52),
      lightBgColor: Color(0xFFFCE8EF),
      subTitle: '大規模火災警報・神戸市中央区',
      actionGuide: '煙を吸わないよう姿勢を低くし、風上にある広い避難場所へ逃げてください。',
    ),
    DisasterType.inlandFlood => const DisasterConfig(
      name: '内水氾濫',
      themeColor: Color(0xFF2B7CD3),
      lightBgColor: Color(0xFFEAF3FC),
      subTitle: '浸水害警報・神戸市中央区',
      actionGuide: '道路の冠水に注意し、マンホールや側溝に近づかず避難してください。',
    ),
    DisasterType.volcano => const DisasterConfig(
      name: '火山現象',
      themeColor: Color(0xFF634538),
      lightBgColor: Color(0xFFF2ECE9),
      subTitle: '噴火警報・神戸市中央区',
      actionGuide: '噴石や火山灰から頭を守り、頑丈な建物や避難所へ避難してください。',
    ),
  };
}

/// 点線の枠（Kairi の DashedBorderPainter）
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFBBBBBB)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 5.0;
    const dashSpace = 4.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
