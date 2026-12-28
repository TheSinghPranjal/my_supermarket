import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';

// --------------------------------------------------------- COUNTER
class CounterPainter extends SizedArtPainter {
  const CounterPainter({this.second = false});
  final bool second;
  @override
  String get cacheKey => 'counter:$second';
  @override
  void paintSized(Canvas c, Size s) {
    Sketch.shape(c, Sketch.rrect(0, s.height * .12, s.width, s.height, 12), Palette.wood, seed: 1, highlight: false);
    Sketch.hatch(c, Sketch.rrect(6, s.height * .2, s.width - 6, s.height - 6, 10), Palette.darkWood, spacing: 22, alpha: .15);
    Sketch.shape(c, Sketch.rrect(-6, 0, s.width + 6, s.height * .16, 8), Palette.beige, seed: 2, highlight: false);
    for (var i = 0; i < 3; i++) {
      final x = s.width * (.18 + i * .32);
      Sketch.shape(c, Sketch.rrect(x - 40, s.height * .4, x + 40, s.height * .8, 8), Palette.lighten(Palette.wood, .1), seed: 3 + i, highlight: false);
    }
  }
}

/// Animated belt; [phase] loops 0..1.
class ConveyorPainter extends CustomPainter {
  const ConveyorPainter(this.phase);
  final double phase;
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromLTRBR(0, 0, s.width, s.height, Radius.circular(s.height / 2));
    c.drawRRect(r, Paint()..color = const Color(0xFF6F6A66));
    c.save();
    c.clipRRect(r);
    final stripe = Paint()
      ..color = const Color(0xFF85807B)
      ..strokeWidth = 6;
    const gap = 34.0;
    final off = phase * gap;
    for (var x = -gap + off; x < s.width + gap; x += gap) {
      c.drawLine(Offset(x, 4), Offset(x - 10, s.height - 4), stripe);
    }
    c.restore();
    Sketch.outline(c, Path()..addRRect(r), seed: 7, width: 2.4);
    for (final x in [s.height / 2, s.width - s.height / 2]) {
      c.drawCircle(Offset(x, s.height / 2), s.height * .3, Paint()..color = Palette.grey);
    }
  }

  @override
  bool shouldRepaint(ConveyorPainter old) => old.phase != phase;
}

class ScannerPainter extends CustomPainter {
  const ScannerPainter({this.flash = 0, this.glow = 0});
  final double flash; // 0..1 flash after a scan
  final double glow; // idle shimmer
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 100);
    Sketch.shape(c, Sketch.rrect(6, 30, 94, 96, 10), Palette.graphite.withValues(alpha: .9), seed: 1, highlight: false);
    final windowCol = Color.lerp(const Color(0xFF3B2F2A), Palette.white, flash)!;
    Sketch.shape(c, Sketch.rrect(16, 40, 84, 80, 6), windowCol, seed: 2, highlight: false);
    final laser = Paint()
      ..color = Color.lerp(Palette.tomato.withValues(alpha: .6 + glow * .3), Palette.green, flash)!
      ..strokeWidth = 3
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    c.drawLine(const Offset(20, 60), const Offset(80, 60), laser);
    c.drawLine(const Offset(30, 46), const Offset(70, 74), laser..strokeWidth = 1.5);
    c.drawLine(const Offset(30, 74), const Offset(70, 46), laser);
    // little light
    c.drawCircle(const Offset(86, 36), 4, Paint()..color = flash > .1 ? Palette.green : Palette.cheese);
    c.restore();
  }

  @override
  bool shouldRepaint(ScannerPainter old) => old.flash != flash || old.glow != glow;
}

class RegisterPainter extends CustomPainter {
  const RegisterPainter({this.drawerOpen = 0, this.display = ''});
  final double drawerOpen;
  final String display;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 160, s.height / 140);
    // drawer
    final dy = drawerOpen * 18;
    Sketch.shape(c, Sketch.rrect(14, 98 + dy, 146, 124 + dy, 6), Palette.beige, seed: 9, highlight: false);
    c.drawCircle(Offset(80, 111 + dy), 4, Paint()..color = Palette.graphite);
    Sketch.shape(c, Sketch.rrect(8, 52, 152, 102, 12), Palette.tomato, seed: 1);
    // keypad
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 4; k++) {
        Sketch.shape(c, Sketch.rrect(24.0 + k * 28, 60.0 + r * 13, 44.0 + k * 28, 70.0 + r * 13, 3),
            [Palette.cheese, Palette.white, Palette.sky, Palette.green][k], seed: r * 4 + k, width: 1, highlight: false);
      }
    }
    // display
    Sketch.shape(c, Sketch.rrect(40, 8, 120, 46, 8), Palette.graphite, seed: 2, highlight: false);
    Sketch.shape(c, Sketch.rrect(46, 14, 114, 40, 5), Palette.mint, seed: 3, highlight: false);
    Sketch.label(c, display, const Offset(80, 27), size: 18, maxWidth: 66);
    c.restore();
  }

  @override
  bool shouldRepaint(RegisterPainter old) => old.drawerOpen != drawerOpen || old.display != display;
}

class CardTerminalPainter extends CustomPainter {
  const CardTerminalPainter({this.success = false, this.waiting = false});
  final bool success;
  final bool waiting;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 140);
    Sketch.shape(c, Sketch.rrect(10, 6, 90, 134, 14), Palette.graphite.withValues(alpha: .85), seed: 1, highlight: false);
    final screen = success ? Palette.green : (waiting ? Palette.sky : Palette.mint);
    Sketch.shape(c, Sketch.rrect(20, 16, 80, 58, 6), screen, seed: 2, highlight: false);
    if (success) {
      Sketch.stroke(c, Path()..moveTo(36, 38)..lineTo(46, 48)..lineTo(66, 26), width: 4, color: Palette.white);
    } else {
      // contactless waves
      for (var i = 0; i < 3; i++) {
        final p = Path()
          ..addArc(Rect.fromCircle(center: const Offset(42, 37), radius: 6.0 + i * 6), -.8, 1.6);
        Sketch.stroke(c, p, seed: i, width: 2, color: Palette.graphite);
      }
    }
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 3; k++) {
        Sketch.shape(c, Sketch.rrect(24.0 + k * 19, 70.0 + r * 18, 38.0 + k * 19, 82.0 + r * 18, 3), Palette.white, seed: r * 3 + k, width: 1, highlight: false);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(CardTerminalPainter old) => old.success != success || old.waiting != waiting;
}

/// The fictional "Happy Card": a smiley face, no numbers at all.
class HappyCardPainter extends CachedArtPainter {
  const HappyCardPainter();
  @override
  String get cacheKey => 'happy_card';
  @override
  Size get designSize => const Size(160, 100);
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(10, 88, 150, 98));
    Sketch.shape(c, Sketch.rrect(4, 4, 156, 92, 12), Palette.purple, seed: 1);
    Sketch.shape(c, Sketch.rrect(16, 30, 44, 52, 4), Palette.cheese, seed: 2, highlight: false);
    Sketch.shape(c, Sketch.circle(118, 44, 22), Palette.cheese, seed: 3);
    c.drawCircle(const Offset(110, 40), 3, Paint()..color = Palette.graphite);
    c.drawCircle(const Offset(126, 40), 3, Paint()..color = Palette.graphite);
    Sketch.stroke(c, Path()..moveTo(108, 50)..quadraticBezierTo(118, 60, 128, 50), width: 2);
    Sketch.label(c, 'HAPPY CARD', const Offset(60, 76), size: 15, color: Palette.white, maxWidth: 110);
  }
}

// ---------------------------------------------------------- MONEY
/// Happy Coins: 1, 2, 5 are coins; 10, 20 are notes.
class MoneyPainter extends CachedArtPainter {
  const MoneyPainter(this.value);
  final int value;
  bool get isNote => value >= 10;
  @override
  String get cacheKey => 'money:$value';
  @override
  Size get designSize => isNote ? const Size(160, 90) : const Size(100, 100);

  static Color colorFor(int v) => switch (v) {
        1 => const Color(0xFFD9A066),
        2 => Palette.grey,
        5 => Palette.cheese,
        10 => Palette.green,
        _ => Palette.sky,
      };

  @override
  void paintArt(Canvas c) {
    final col = colorFor(value);
    if (isNote) {
      Sketch.shadow(c, const Rect.fromLTRB(10, 80, 150, 90));
      Sketch.shape(c, Sketch.rrect(4, 6, 156, 82, 8), col, seed: value);
      Sketch.shape(c, Sketch.rrect(12, 14, 148, 74, 6), Palette.lighten(col, .12), seed: value + 1, width: 1.2, highlight: false);
      Sketch.shape(c, Sketch.circle(80, 44, 22), Palette.cream, seed: value + 2, highlight: false);
      Sketch.label(c, '$value', const Offset(80, 44), size: 28, maxWidth: 60);
      Sketch.label(c, '$value', const Offset(28, 30), size: 16, maxWidth: 30);
      Sketch.label(c, '$value', const Offset(132, 60), size: 16, maxWidth: 30);
      // smiley sun motif
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        c.drawLine(Offset(80 + math.cos(a) * 26, 44 + math.sin(a) * 26), Offset(80 + math.cos(a) * 32, 44 + math.sin(a) * 32),
            Paint()..color = Palette.darken(col, .2)..strokeWidth = 2);
      }
    } else {
      final r = 30.0 + value * 3;
      Sketch.shadow(c, Rect.fromLTRB(50 - r, 86, 50 + r, 96));
      Sketch.shape(c, Sketch.circle(50, 50, r), col, seed: value);
      Sketch.outline(c, Sketch.circle(50, 50, r - 6), seed: value + 3, width: 1.2, color: Palette.darken(col, .3));
      Sketch.label(c, '$value', const Offset(50, 50), size: r * .9, maxWidth: 60);
    }
  }
}

// ---------------------------------------------------------- SCALE
class ScalePainter extends CustomPainter {
  const ScalePainter({required this.fill, required this.display, this.target, this.showNumbers = true});
  final double fill; // 0..1+ progress toward the target
  final String display;
  final double? target; // 0..1 marker
  final bool showNumbers;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 300, s.height / 260);
    Sketch.shadow(c, const Rect.fromLTRB(30, 244, 270, 258));
    // body
    Sketch.shape(c, Sketch.rrect(30, 120, 270, 250, 18), Palette.white, seed: 1);
    // plate
    Sketch.shape(c, Sketch.rrect(10, 96, 290, 122, 10), Palette.grey, seed: 2);
    Sketch.shape(c, Sketch.rrect(120, 112, 180, 130, 3), Palette.darken(Palette.grey, .15), seed: 3, highlight: false);
    // display panel
    Sketch.shape(c, Sketch.rrect(56, 140, 244, 200, 10), Palette.graphite, seed: 4, highlight: false);
    Sketch.shape(c, Sketch.rrect(64, 148, 236, 192, 6), Palette.mint, seed: 5, highlight: false);
    if (showNumbers) {
      Sketch.label(c, display, const Offset(150, 170), size: 28, maxWidth: 170);
    } else {
      // picture gauge for juniors
      final gauge = Rect.fromLTWH(74, 160, 152 * fill.clamp(0.0, 1.0), 20);
      c.drawRRect(RRect.fromRectAndRadius(gauge, const Radius.circular(8)), Paint()..color = Palette.green);
      Sketch.outline(c, Sketch.rrect(74, 160, 226, 180, 8), seed: 6, width: 1.6);
    }
    if (target != null && showNumbers) {
      final x = 74 + 152 * target!.clamp(0.0, 1.0);
      Sketch.line(c, Offset(x, 186), Offset(x, 194), seed: 7, width: 2, color: Palette.tomato);
    }
    // weigh button
    Sketch.shape(c, Sketch.circle(150, 224, 14), Palette.tomato, seed: 8);
    c.restore();
  }

  @override
  bool shouldRepaint(ScalePainter old) =>
      old.fill != fill || old.display != display || old.target != target || old.showNumbers != showNumbers;
}

class ReceiptPainter extends CustomPainter {
  const ReceiptPainter();
  @override
  void paint(Canvas c, Size s) {
    final p = Path()..moveTo(0, 0)..lineTo(s.width, 0)..lineTo(s.width, s.height - 8);
    const teeth = 10;
    for (var i = teeth; i >= 0; i--) {
      p.lineTo(s.width * i / teeth, s.height - (i.isEven ? 0 : 8));
    }
    p.close();
    Sketch.watercolor(c, p, Palette.white, seed: 2, highlight: false);
    Sketch.outline(c, p, seed: 3, width: 1.4);
  }

  @override
  bool shouldRepaint(ReceiptPainter old) => false;
}
