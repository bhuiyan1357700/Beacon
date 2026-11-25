import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Figma から書き出したアイコン（assets/images/*.svg）
enum AppIcon {
  navHome('nav_home.svg', 24, 24),
  navPractice('nav_practice.svg', 24, 24),
  navSettings('nav_settings.svg', 24, 24),
  shelterPin('shelter_pin.svg', 32, 40),
  currentLocation('current_location.svg', 22, 22),
  locateButton('locate_button.svg', 48, 48),
  warning('warning.svg', 44.2414, 35.0433),
  arrived('arrived.svg', 120, 120),
  direction('direction.svg', 26.7607, 35.2796),
  info('info_circle.svg', 32, 32);

  const AppIcon(this.file, this.width, this.height);

  final String file;

  /// SVG 本来の大きさ
  final double width;
  final double height;

  /// アイコンを表示する。[color] を渡すと、その色で塗る（下メニューの選択中など）。
  Widget build({double? width, double? height, Color? color}) =>
      SvgPicture.asset(
        'assets/images/$file',
        width: width ?? this.width,
        height: height ?? this.height,
        colorFilter:
            color == null ? null : ColorFilter.mode(color, BlendMode.srcIn),
      );
}
