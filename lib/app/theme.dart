import 'package:flutter/material.dart';

import '../core/sketch/palette.dart';

const kFont = 'PatrickHand';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    scaffoldBackgroundColor: Palette.cream,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.green,
      surface: Palette.cream,
      primary: Palette.darkGreen,
      secondary: Palette.tomato,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: kFont,
      bodyColor: Palette.graphite,
      displayColor: Palette.graphite,
    ),
  );
}

/// Responsive sizing against the 1920×1080 reference composition.
extension Responsive on BuildContext {
  Size get screen => MediaQuery.sizeOf(this);

  /// One reference pixel at 1080p height, scaled to this screen.
  double get u {
    final s = screen;
    final byH = s.height / 1080;
    final byW = s.width / 1920;
    return (byH < byW ? byH : byW).clamp(.3, 3.0);
  }

  TextStyle ts(double size, {Color color = Palette.graphite, FontWeight? weight, double? height}) =>
      TextStyle(fontFamily: kFont, fontSize: size * u, color: color, fontWeight: weight, height: height);
}
