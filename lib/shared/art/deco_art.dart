import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';

/// Decoration drawing helpers shared by scene painters.
abstract final class Deco {
  static void windowStar(Canvas c, Offset o, double r) =>
      Sketch.shape(c, Sketch.star(o, r), Palette.cheese, seed: o.dx.toInt(), width: 1.2);

  static void bunting(Canvas c, Offset a, Offset b, double size) {
    final rope = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo((a.dx + b.dx) / 2, a.dy + size * 1.2, b.dx, b.dy);
    Sketch.stroke(c, rope, width: 1.4);
    final m = rope.computeMetrics().first;
    const cols = [Palette.tomato, Palette.cheese, Palette.green, Palette.sky, Palette.purple];
    var i = 0;
    for (var d = size; d < m.length - size / 2; d += size * 1.6) {
      final t = m.getTangentForOffset(d)!;
      final p = t.position;
      Sketch.shape(c, Sketch.poly([p + Offset(-size / 2, 0), p + Offset(size / 2, 0), p + Offset(0, size * 1.1)]),
          cols[i++ % cols.length], seed: i, width: 1.2, highlight: false);
    }
  }

  static void flowerPot(Canvas c, Offset base, double h) {
    final w = h * .6;
    Sketch.shape(c, Sketch.poly([base + Offset(-w / 2, -h * .4), base + Offset(w / 2, -h * .4), base + Offset(w * .35, 0), base + Offset(-w * .35, 0)]),
        Palette.tomato, seed: 1);
    const cols = [Palette.pink, Palette.cheese, Palette.purple];
    for (var i = 0; i < 3; i++) {
      final top = base + Offset((i - 1) * w * .35, -h * (.85 + (i == 1 ? .15 : 0)));
      Sketch.line(c, base + Offset((i - 1) * w * .15, -h * .4), top, seed: i, width: 1.6, color: Palette.darkGreen);
      for (var k = 0; k < 5; k++) {
        final a = k * math.pi * 2 / 5;
        Sketch.watercolor(c, Sketch.circle(top.dx + math.cos(a) * h * .07, top.dy + math.sin(a) * h * .07, h * .06), cols[i], seed: k + i, highlight: false);
      }
      Sketch.watercolor(c, Sketch.circle(top.dx, top.dy, h * .045), Palette.sun, seed: i, highlight: false);
    }
  }

  static void balloonBunch(Canvas c, Offset base, double h) {
    const cols = [Palette.tomato, Palette.sky, Palette.cheese];
    for (var i = 0; i < 3; i++) {
      final cen = base + Offset((i - 1) * h * .22, -h * (.75 + (i == 1 ? .15 : 0)));
      Sketch.stroke(c, Path()..moveTo(base.dx, base.dy)..quadraticBezierTo(cen.dx, base.dy - h * .3, cen.dx, cen.dy + h * .14),
          seed: i, width: 1);
      Sketch.shape(c, Sketch.oval(cen.dx, cen.dy, h * .12, h * .15), cols[i], seed: i + 3);
    }
  }

  /// Seasonal display: a little pumpkin & snowman stand.
  static void seasonal(Canvas c, Offset base, double h) {
    Sketch.shape(c, Sketch.circle(base.dx - h * .25, base.dy - h * .18, h * .18), Palette.orange, seed: 1);
    Sketch.shape(c, Sketch.circle(base.dx + h * .2, base.dy - h * .2, h * .2), Palette.white, seed: 2);
    Sketch.shape(c, Sketch.circle(base.dx + h * .2, base.dy - h * .52, h * .13), Palette.white, seed: 3);
    c.drawCircle(base + Offset(h * .16, -h * .55), 2, Paint()..color = Palette.graphite);
    c.drawCircle(base + Offset(h * .24, -h * .55), 2, Paint()..color = Palette.graphite);
    Sketch.shape(c, Sketch.poly([base + Offset(h * .2, -h * .5), base + Offset(h * .32, -h * .48), base + Offset(h * .2, -h * .46)]),
        Palette.orange, seed: 4, width: 1, highlight: false);
  }
}

// ------------------------------------------------------------- ICONS
class StarIconPainter extends CachedArtPainter {
  const StarIconPainter({this.filled = true});
  final bool filled;
  @override
  String get cacheKey => 'star:$filled';
  @override
  void paintArt(Canvas c) {
    final p = Sketch.star(const Offset(50, 54), 44, .48);
    if (filled) {
      Sketch.shape(c, p, Palette.cheese, seed: 1, width: 3);
    } else {
      Sketch.watercolor(c, p, Palette.beige, seed: 1, highlight: false);
      Sketch.outline(c, p, seed: 2, width: 3, color: Palette.grey);
    }
  }
}

class CoinIconPainter extends CachedArtPainter {
  const CoinIconPainter();
  @override
  String get cacheKey => 'coin_icon';
  @override
  void paintArt(Canvas c) {
    Sketch.shape(c, Sketch.circle(50, 50, 44), Palette.cheese, seed: 1, width: 3);
    Sketch.outline(c, Sketch.circle(50, 50, 33), seed: 2, width: 2, color: Palette.darken(Palette.cheese, .25));
    final heart = Path()
      ..moveTo(50, 68)
      ..cubicTo(26, 52, 36, 28, 50, 42)
      ..cubicTo(64, 28, 74, 52, 50, 68)
      ..close();
    Sketch.shape(c, heart, Palette.tomato, seed: 3, width: 2);
  }
}

class LockPainter extends CachedArtPainter {
  const LockPainter();
  @override
  String get cacheKey => 'lock';
  @override
  void paintArt(Canvas c) {
    Sketch.stroke(c, Path()..addArc(const Rect.fromLTRB(28, 12, 72, 62), math.pi, math.pi), width: 8, color: Palette.grey);
    Sketch.shape(c, Sketch.rrect(18, 40, 82, 92, 10), Palette.cheese, seed: 1, width: 3);
    Sketch.shape(c, Sketch.circle(50, 62, 7), Palette.graphite, seed: 2, highlight: false);
  }
}

class BadgeMedalPainter extends CachedArtPainter {
  const BadgeMedalPainter(this.color, {this.earned = true});
  final Color color;
  final bool earned;
  @override
  String get cacheKey => 'medal:${color.toARGB32()}:$earned';
  @override
  void paintArt(Canvas c) {
    final col = earned ? color : Palette.beige;
    Sketch.shape(c, Sketch.poly(const [Offset(30, 4), Offset(46, 4), Offset(52, 44), Offset(38, 44)]), earned ? Palette.tomato : Palette.grey, seed: 1);
    Sketch.shape(c, Sketch.poly(const [Offset(54, 4), Offset(70, 4), Offset(62, 44), Offset(48, 44)]), earned ? Palette.sky : Palette.grey, seed: 2);
    Sketch.shape(c, Sketch.circle(50, 64, 30), col, seed: 3, width: 2.6);
    Sketch.shape(c, Sketch.star(const Offset(50, 64), 18), earned ? Palette.cheese : Palette.cream, seed: 4, width: 1.6);
  }
}

/// The tutorial pointing hand.
class HandPointerPainter extends CachedArtPainter {
  const HandPointerPainter();
  @override
  String get cacheKey => 'hand';
  @override
  void paintArt(Canvas c) {
    final p = Path()
      ..moveTo(40, 10)
      ..quadraticBezierTo(48, 4, 54, 12)
      ..lineTo(56, 44)
      ..quadraticBezierTo(66, 38, 72, 46)
      ..quadraticBezierTo(82, 44, 84, 54)
      ..quadraticBezierTo(92, 54, 92, 66)
      ..lineTo(88, 82)
      ..quadraticBezierTo(80, 96, 62, 96)
      ..lineTo(48, 96)
      ..quadraticBezierTo(36, 94, 30, 80)
      ..lineTo(22, 60)
      ..quadraticBezierTo(22, 50, 32, 54)
      ..lineTo(38, 62)
      ..close();
    Sketch.shape(c, p, Palette.white, seed: 1, width: 2.6);
    Sketch.shape(c, Sketch.rrect(44, 92, 88, 100, 3), Palette.tomato, seed: 2, highlight: false);
  }
}

// --------------------------------------------------- MINI-GAME PROPS
class SpillPainter extends CachedArtPainter {
  const SpillPainter(this.color);
  final Color color;
  @override
  String get cacheKey => 'spill:${color.toARGB32()}';
  @override
  void paintArt(Canvas c) {
    final r = SketchRandom(color.toARGB32());
    final p = Path();
    const n = 14;
    for (var i = 0; i <= n; i++) {
      final a = i * math.pi * 2 / n;
      final rad = (i == n ? 1.0 : 1) * r.range(26, 40);
      final pt = Offset(50 + math.cos(a) * rad, 60 + math.sin(a) * rad * .6);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    Sketch.watercolor(c, p, color.withValues(alpha: .8), seed: 1);
    Sketch.outline(c, p, seed: 2, width: 1.4);
  }
}

class MopPainter extends CachedArtPainter {
  const MopPainter();
  @override
  String get cacheKey => 'mop';
  @override
  void paintArt(Canvas c) {
    Sketch.line(c, const Offset(60, 4), const Offset(46, 70), width: 5, color: Palette.wood);
    for (var i = 0; i < 9; i++) {
      Sketch.line(c, Offset(46, 70), Offset(26.0 + i * 5, 96), seed: i, width: 3, color: Palette.sky);
    }
    Sketch.shape(c, Sketch.rrect(36, 64, 58, 74, 3), Palette.tomato, seed: 3, highlight: false);
  }
}

class BinPainter extends CachedArtPainter {
  const BinPainter({this.full = true});
  final bool full;
  @override
  String get cacheKey => 'bin:$full';
  @override
  void paintArt(Canvas c) {
    if (full) {
      for (var i = 0; i < 4; i++) {
        Sketch.shape(c, Sketch.circle(32.0 + i * 12, 26.0 + (i.isOdd ? 4 : 0), 9),
            [Palette.beige, Palette.peach, Palette.white, Palette.grey][i], seed: i, width: 1.2, highlight: false);
      }
    }
    Sketch.shape(c, Sketch.poly(const [Offset(20, 30), Offset(80, 30), Offset(72, 96), Offset(28, 96)]), Palette.green, seed: 5);
    Sketch.shape(c, Sketch.rrect(16, 26, 84, 36, 4), Palette.darkGreen, seed: 6, highlight: false);
    for (var i = 0; i < 3; i++) {
      Sketch.line(c, Offset(38.0 + i * 12, 44), Offset(40.0 + i * 10, 88), seed: i, width: 1.4, color: Palette.darkGreen);
    }
  }
}

class GiftBoxPainter extends CachedArtPainter {
  const GiftBoxPainter({required this.paper, this.ribbon, this.wrapped = true});
  final Color paper;
  final Color? ribbon;
  final bool wrapped;
  @override
  String get cacheKey => 'gift:${paper.toARGB32()}:${ribbon?.toARGB32()}:$wrapped';
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(14, 88, 86, 98));
    final body = wrapped ? paper : const Color(0xFFD9B48A);
    Sketch.shape(c, Sketch.rrect(16, 44, 84, 94, 4), body, seed: 1);
    Sketch.shape(c, Sketch.rrect(12, 34, 88, 48, 4), Palette.lighten(body, .05), seed: 2);
    if (wrapped) {
      final dots = Paint()..color = Palette.white.withValues(alpha: .7);
      for (var i = 0; i < 12; i++) {
        c.drawCircle(Offset(24.0 + (i % 4) * 16, 56.0 + (i ~/ 4) * 12), 2.4, dots);
      }
    }
    if (ribbon != null) {
      Sketch.shape(c, Sketch.rrect(44, 34, 56, 94, 1), ribbon!, seed: 3, width: 1.4, highlight: false);
      Sketch.shape(c, Sketch.oval(40, 28, 12, 8), ribbon!, seed: 4, width: 1.4);
      Sketch.shape(c, Sketch.oval(60, 28, 12, 8), ribbon!, seed: 5, width: 1.4);
      Sketch.shape(c, Sketch.circle(50, 32, 5), Palette.darken(ribbon!, .1), seed: 6, width: 1.4, highlight: false);
    }
  }
}

class ClawMachinePainter extends SizedArtPainter {
  const ClawMachinePainter();
  @override
  String get cacheKey => 'claw_machine';
  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    Sketch.shape(c, Sketch.rrect(0, 0, w, h, 18), Palette.purple, seed: 1, highlight: false);
    Sketch.shape(c, Sketch.rrect(w * .06, h * .1, w * .94, h * .72, 10), Palette.sky.withValues(alpha: .7), seed: 2, highlight: false);
    Sketch.shape(c, Sketch.rrect(w * .1, h * .02, w * .9, h * .09, 8), Palette.cheese, seed: 3, highlight: false);
    Sketch.label(c, 'TOY CATCHER', Offset(w / 2, h * .055), size: h * .045, maxWidth: w * .8);
    Sketch.shape(c, Sketch.rrect(w * .7, h * .5, w * .92, h * .72, 6), Palette.tomato.withValues(alpha: .8), seed: 4, highlight: false);
    Sketch.label(c, 'PRIZE', Offset(w * .81, h * .61), size: h * .035, color: Palette.white, maxWidth: w * .2);
    Sketch.shape(c, Sketch.rrect(w * .04, h * .76, w * .96, h * .96, 10), Palette.lilac, seed: 5, highlight: false);
  }
}

class PopcornMachinePainter extends CustomPainter {
  const PopcornMachinePainter({required this.kernels, required this.popped});
  final int kernels;
  final int popped;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 200, s.height / 260);
    Sketch.shape(c, Sketch.rrect(14, 200, 186, 256, 10), Palette.tomato, seed: 1);
    Sketch.shape(c, Sketch.rrect(20, 40, 180, 202, 10), Palette.sky.withValues(alpha: .55), seed: 2, highlight: false);
    Sketch.shape(c, Sketch.poly(const [Offset(10, 44), Offset(100, 4), Offset(190, 44)]), Palette.tomato, seed: 3);
    Sketch.label(c, 'POPCORN', const Offset(100, 30), size: 18, color: Palette.white, maxWidth: 120);
    Sketch.shape(c, Sketch.rrect(70, 60, 130, 90, 6), Palette.grey, seed: 4);
    final r = SketchRandom(popped + 3);
    for (var i = 0; i < popped; i++) {
      final o = Offset(r.range(34, 166), r.range(110, 196));
      Sketch.watercolor(c, Sketch.circle(o.dx, o.dy, 9), Palette.white, seed: i, highlight: false);
      Sketch.outline(c, Sketch.circle(o.dx, o.dy, 9), seed: i, width: 1);
    }
    for (var i = 0; i < kernels; i++) {
      c.drawOval(Rect.fromCenter(center: Offset(82.0 + (i % 5) * 9, 76.0 + (i ~/ 5) * 6), width: 6, height: 4),
          Paint()..color = Palette.cheese);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PopcornMachinePainter old) => old.kernels != kernels || old.popped != popped;
}

class PopcornTubPainter extends CustomPainter {
  const PopcornTubPainter(this.fill);
  final double fill;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 120);
    if (fill > 0) {
      final r = SketchRandom(9);
      final n = (fill * 14).round();
      for (var i = 0; i < n; i++) {
        Sketch.watercolor(c, Sketch.circle(r.range(26, 74), 40 - r.range(0, 22) * fill, 10), Palette.white, seed: i, highlight: false);
      }
    }
    final tub = Sketch.poly(const [Offset(18, 40), Offset(82, 40), Offset(72, 116), Offset(28, 116)]);
    Sketch.shape(c, tub, Palette.white, seed: 1);
    for (var i = 0; i < 4; i++) {
      final x0 = 22.0 + i * 16;
      Sketch.watercolor(c, Sketch.poly([Offset(x0, 40), Offset(x0 + 8, 40), Offset(x0 + 6 - i * .5, 116), Offset(x0 + 1, 116)]),
          Palette.tomato, seed: i, highlight: false);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PopcornTubPainter old) => old.fill != fill;
}

// ------------------------------------------------------------ FLOWER STALL
/// Draws one five-petal flower head centred at [o] with radius [r].
void drawFlowerHead(Canvas c, Offset o, double r, Color color, {int seed = 1}) {
  for (var k = 0; k < 5; k++) {
    final a = -math.pi / 2 + k * math.pi * 2 / 5;
    final p = Sketch.oval(o.dx + math.cos(a) * r * .55, o.dy + math.sin(a) * r * .55, r * .5, r * .5);
    Sketch.watercolor(c, p, color, seed: seed + k, highlight: false);
    Sketch.outline(c, p, seed: seed + k, width: 1.1);
  }
  final mid = Sketch.circle(o.dx, o.dy, r * .32);
  Sketch.watercolor(c, mid, color == Palette.sun ? Palette.orange : Palette.sun, seed: seed, highlight: false);
  Sketch.outline(c, mid, seed: seed + 9, width: 1.1);
}

class FlowerHeadPainter extends CachedArtPainter {
  const FlowerHeadPainter(this.color);
  final Color color;
  @override
  String get cacheKey => 'flowerhead:${color.toARGB32()}';
  @override
  void paintArt(Canvas c) => drawFlowerHead(c, const Offset(50, 50), 44, color, seed: 3);
}

/// A tin bucket full of one colour of flowers.
class FlowerBucketPainter extends CachedArtPainter {
  const FlowerBucketPainter(this.color);
  final Color color;
  @override
  String get cacheKey => 'flowerbucket:${color.toARGB32()}';
  @override
  Size get designSize => const Size(100, 130);
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(16, 118, 84, 128));
    const heads = [Offset(30, 34), Offset(50, 22), Offset(70, 34), Offset(40, 52), Offset(62, 52)];
    for (var i = 0; i < heads.length; i++) {
      Sketch.line(c, heads[i], Offset(44.0 + i * 3, 80), seed: i, width: 1.6, color: Palette.darkGreen);
    }
    Sketch.shape(c, Sketch.oval(34, 66, 9, 5), Palette.leaf, seed: 8, width: 1.2, highlight: false);
    Sketch.shape(c, Sketch.oval(66, 64, 9, 5), Palette.leaf, seed: 9, width: 1.2, highlight: false);
    for (var i = 0; i < heads.length; i++) {
      drawFlowerHead(c, heads[i], 13, color, seed: i * 7);
    }
    Sketch.shape(c, Sketch.poly(const [Offset(18, 74), Offset(82, 74), Offset(74, 124), Offset(26, 124)]), Palette.grey, seed: 4);
    Sketch.shape(c, Sketch.rrect(14, 70, 86, 80, 4), Palette.lighten(Palette.grey, .1), seed: 5, highlight: false);
  }
}

/// A bouquet in a paper cone. [wrapped] adds a ribbon bow.
class BouquetPainter extends CachedArtPainter {
  const BouquetPainter(this.colors, {this.wrapped = false});
  final List<Color> colors;
  final bool wrapped;
  @override
  String get cacheKey => 'bouquet:${colors.map((e) => e.toARGB32()).join(',')}:$wrapped';
  @override
  Size get designSize => const Size(120, 160);
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(40, 148, 80, 156));
    final n = colors.length;
    final heads = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(60 + math.cos(-math.pi / 2 + (i - (n - 1) / 2) * .42) * (34 + (i % 2) * 14),
            70 + math.sin(-math.pi / 2 + (i - (n - 1) / 2) * .42) * (34 + (i % 2) * 14)),
    ];
    for (var i = 0; i < n; i++) {
      Sketch.line(c, heads[i], const Offset(60, 120), seed: i, width: 1.6, color: Palette.darkGreen);
    }
    for (var i = 0; i < n; i++) {
      drawFlowerHead(c, heads[i], 15, colors[i], seed: i * 5 + 1);
    }
    // paper cone
    Sketch.shape(c, Sketch.poly(const [Offset(22, 86), Offset(98, 86), Offset(64, 154), Offset(56, 154)]),
        wrapped ? Palette.lilac : const Color(0xFFE8D2B0), seed: 2);
    Sketch.line(c, const Offset(40, 96), const Offset(58, 146), seed: 3, width: 1, color: Palette.wood);
    if (wrapped) {
      Sketch.shape(c, Sketch.oval(50, 118, 12, 8), Palette.tomato, seed: 6, width: 1.4);
      Sketch.shape(c, Sketch.oval(70, 118, 12, 8), Palette.tomato, seed: 7, width: 1.4);
      Sketch.shape(c, Sketch.circle(60, 119, 5), Palette.darken(Palette.tomato, .1), seed: 8, width: 1.4, highlight: false);
    }
  }
}

// --------------------------------------------------------- BAKERY SAMPLES
class CuttingBoardPainter extends CachedArtPainter {
  const CuttingBoardPainter();
  @override
  String get cacheKey => 'cuttingboard';
  @override
  Size get designSize => const Size(160, 100);
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(10, 84, 150, 96));
    Sketch.shape(c, Sketch.rrect(6, 20, 154, 88, 14), Palette.wood, seed: 1);
    Sketch.shape(c, Sketch.circle(140, 34, 5), Palette.cream, seed: 2, width: 1.2, highlight: false);
    for (var i = 0; i < 3; i++) {
      Sketch.line(c, Offset(24.0, 40.0 + i * 16), Offset(120.0, 42.0 + i * 16), seed: i, width: .8, color: Palette.darkWood);
    }
  }
}

/// Little toothpick with a paper flag, stuck in a sample piece.
class ToothpickPainter extends CachedArtPainter {
  const ToothpickPainter();
  @override
  String get cacheKey => 'toothpick';
  @override
  void paintArt(Canvas c) {
    Sketch.line(c, const Offset(50, 96), const Offset(50, 14), seed: 1, width: 3, color: Palette.crust);
    Sketch.shape(c, Sketch.poly(const [Offset(50, 12), Offset(86, 22), Offset(50, 34)]), Palette.tomato, seed: 2, width: 1.4);
  }
}

/// Knife-cut lines drawn over the treat on the board.
class CutLinesPainter extends CustomPainter {
  const CutLinesPainter(this.cuts);
  final int cuts;
  @override
  void paint(Canvas c, Size s) {
    final lines = [
      (Offset(s.width / 2, s.height * .1), Offset(s.width / 2, s.height * .9)),
      (Offset(s.width * .1, s.height / 2), Offset(s.width * .9, s.height / 2)),
      (Offset(s.width * .2, s.height * .2), Offset(s.width * .8, s.height * .8)),
    ];
    for (var i = 0; i < cuts && i < lines.length; i++) {
      Sketch.line(c, lines[i].$1, lines[i].$2, seed: i + 4, width: 3, color: Palette.cream);
      Sketch.line(c, lines[i].$1, lines[i].$2, seed: i + 7, width: 1.2, color: Palette.graphite);
    }
  }

  @override
  bool shouldRepaint(CutLinesPainter old) => old.cuts != cuts;
}
