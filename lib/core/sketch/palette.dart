import 'package:flutter/painting.dart';

/// The storybook palette (see docs/ASSET_BIBLE.md).
abstract final class Palette {
  static const cream = Color(0xFFFFF3E2);
  static const beige = Color(0xFFEBDAC1);
  static const green = Color(0xFF9BBE88);
  static const tomato = Color(0xFFE67B70);
  static const cheese = Color(0xFFF1CE7B);
  static const sky = Color(0xFFB7D9E7);
  static const peach = Color(0xFFEBAF93);
  static const purple = Color(0xFFC5B4D7);
  static const wood = Color(0xFFB18B69);
  static const graphite = Color(0xFF5B4636);

  // Extended companions, all desaturated to sit with the core palette.
  static const darkGreen = Color(0xFF6E9A5E);
  static const leaf = Color(0xFF86B870);
  static const orange = Color(0xFFF2A65A);
  static const banana = Color(0xFFF5D76E);
  static const brownBread = Color(0xFFD29A5C);
  static const crust = Color(0xFFB9783F);
  static const chocolate = Color(0xFF8A5A3C);
  static const pink = Color(0xFFF2B5C4);
  static const berry = Color(0xFFD65F6E);
  static const grape = Color(0xFF9C7FC0);
  static const blue = Color(0xFF7FB2D6);
  static const deepBlue = Color(0xFF5E8DB8);
  static const white = Color(0xFFFFFCF6);
  static const grey = Color(0xFFBDB5AA);
  static const darkWood = Color(0xFF8C6A4E);
  static const paperShadow = Color(0x335B4636);
  static const mint = Color(0xFFBFE3CF);
  static const lilac = Color(0xFFDCCFEA);
  static const sun = Color(0xFFFFE3A3);

  static Color darken(Color c, [double amount = .2]) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Color lighten(Color c, [double amount = .15]) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }
}
