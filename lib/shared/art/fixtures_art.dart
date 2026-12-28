import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';

const _metal = Color(0xFFA9B7C2);

// ---------------------------------------------------------------- TROLLEY
/// The trolley is drawn in two layers so products can sit *inside* it.
class TrolleyBackPainter extends CachedArtPainter {
  const TrolleyBackPainter({this.big = false});
  final bool big;
  @override
  String get cacheKey => 'trolley_back:$big';
  @override
  Size get designSize => const Size(200, 170);

  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(30, 156, 180, 168));
    // handle
    Sketch.line(c, const Offset(8, 30), const Offset(30, 40), width: 5, color: _metal);
    Sketch.shape(c, Sketch.rrect(2, 24, 18, 36, 5), Palette.tomato, seed: 1);
    // chassis
    Sketch.line(c, const Offset(44, 128), const Offset(176, 128), width: 4, color: _metal, seed: 2);
    Sketch.line(c, const Offset(50, 128), const Offset(40, 150), width: 4, color: _metal, seed: 3);
    Sketch.line(c, const Offset(168, 128), const Offset(172, 150), width: 4, color: _metal, seed: 4);
    for (final x in const [42.0, 70.0, 150.0, 174.0]) {
      Sketch.shape(c, Sketch.circle(x, 154, 9), Palette.graphite, seed: x.toInt(), highlight: false);
      c.drawCircle(Offset(x, 154), 3, Paint()..color = Palette.grey);
    }
    // basket inside fill
    final basket = Sketch.poly(const [Offset(28, 40), Offset(194, 40), Offset(176, 122), Offset(48, 122)]);
    Sketch.watercolor(c, basket, Palette.sky.withValues(alpha: .55), seed: 9, highlight: false);
  }
}

class TrolleyFrontPainter extends CachedArtPainter {
  const TrolleyFrontPainter();
  @override
  String get cacheKey => 'trolley_front';
  @override
  Size get designSize => const Size(200, 170);

  @override
  void paintArt(Canvas c) {
    final mesh = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _metal.withValues(alpha: .8);
    // lower mesh only (keeps contents visible)
    for (var i = 0; i <= 10; i++) {
      final x = 40.0 + i * 13.5;
      c.drawPath(Sketch.wobble(Path()..moveTo(x, 84)..lineTo(x + (i - 5) * -.9, 122), seed: i, amp: .6), mesh);
    }
    for (var j = 0; j < 3; j++) {
      final y = 88.0 + j * 12;
      c.drawPath(Sketch.wobble(Path()..moveTo(36 + j * 4.0, y)..lineTo(186 - j * 3.0, y), seed: 20 + j, amp: .6), mesh);
    }
    final outline = Sketch.poly(const [Offset(28, 40), Offset(194, 40), Offset(176, 122), Offset(48, 122)]);
    Sketch.outline(c, outline, seed: 30, width: 3, color: Palette.darken(_metal, .3));
    // front band with a little logo
    Sketch.shape(c, Sketch.rrect(34, 78, 190, 88, 4), Palette.tomato, seed: 31, width: 1.6);
    Sketch.label(c, 'MY SUPERMARKET', const Offset(112, 83), size: 8, color: Palette.white, maxWidth: 140);
  }
}

// ----------------------------------------------------------------- BASKET
class BasketPainter extends CachedArtPainter {
  const BasketPainter({this.color = Palette.tomato});
  final Color color;
  @override
  String get cacheKey => 'basket:${color.toARGB32()}';
  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(14, 86, 86, 96));
    final handle = Path()
      ..moveTo(22, 50)
      ..quadraticBezierTo(50, 4, 78, 50);
    Sketch.stroke(c, handle, width: 4, color: Palette.darken(color, .1));
    final body = Sketch.poly(const [Offset(10, 48), Offset(90, 48), Offset(80, 92), Offset(20, 92)]);
    Sketch.shape(c, body, color, seed: 2);
    for (var i = 1; i < 6; i++) {
      Sketch.line(c, Offset(12.0 + i * 13, 52), Offset(18.0 + i * 11, 90), seed: i, width: 1.2, color: Palette.white);
    }
  }
}

// ------------------------------------------------------------- SHELF UNIT
enum FixtureKind { shelf, crates, fridge, freezer }

/// Wooden shelf unit / crates / fridge / freezer body sized to the aisle.
class FixturePainter extends SizedArtPainter {
  const FixturePainter(this.kind, this.rows, {this.wood = Palette.wood, this.capacityUp = false});
  final FixtureKind kind;
  final int rows;
  final Color wood;
  final bool capacityUp;

  @override
  String get cacheKey => 'fixture:${kind.name}:$rows:${wood.toARGB32()}:$capacityUp';

  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    switch (kind) {
      case FixtureKind.shelf:
        Sketch.shape(c, Sketch.rrect(4, 4, w - 4, h - 4, 10), Palette.lighten(wood, .18), seed: 1, highlight: false);
        Sketch.hatch(c, Sketch.rrect(8, 8, w - 8, h - 8, 8), Palette.darken(wood, .1), spacing: 18, alpha: .12);
        for (var r = 1; r <= rows; r++) {
          final y = h * r / rows - 10;
          Sketch.shape(c, Sketch.rrect(0, y - 6, w, y + 8, 3), wood, seed: 10 + r, width: 2, highlight: false);
          if (capacityUp) {
            Sketch.shape(c, Sketch.rrect(w * .02, y - 4, w * .98, y, 1), Palette.cheese, seed: 30 + r, width: 1, highlight: false);
          }
        }
      case FixtureKind.crates:
        Sketch.shape(c, Sketch.rrect(4, 4, w - 4, h - 4, 10), Palette.lighten(Palette.green, .2), seed: 2, highlight: false);
        for (var r = 1; r <= rows; r++) {
          final y = h * r / rows - 8;
          Sketch.shape(c, Sketch.rrect(0, y - 8, w, y + 8, 3), Palette.wood, seed: 20 + r, width: 2, highlight: false);
          for (var k = 0; k < 2; k++) {
            Sketch.line(c, Offset(6, y - 3 + k * 6.0), Offset(w - 6, y - 3 + k * 6.0), seed: r * 3 + k, width: .9, color: Palette.darkWood);
          }
        }
        // awning
        final aw = Path();
        const scallops = 12;
        aw.moveTo(0, 0);
        aw.lineTo(w, 0);
        aw.lineTo(w, 14);
        for (var i = scallops; i >= 0; i--) {
          aw.quadraticBezierTo(w * (i + .5) / scallops, 28, w * i / scallops, 14);
        }
        aw.close();
        Sketch.shape(c, aw, Palette.green, seed: 40, highlight: false);
      case FixtureKind.fridge:
        Sketch.shape(c, Sketch.rrect(2, 2, w - 2, h - 2, 14), Palette.white, seed: 3, highlight: false);
        Sketch.watercolor(c, Sketch.rrect(14, 14, w - 14, h - 14, 8), Palette.sky.withValues(alpha: .6), seed: 4, highlight: false);
        for (var r = 1; r <= rows; r++) {
          final y = h * r / rows - 12;
          Sketch.shape(c, Sketch.rrect(14, y - 3, w - 14, y + 5, 2), Palette.grey, seed: 50 + r, width: 1.4, highlight: false);
        }
        // little cold sparkle
        for (var i = 0; i < 6; i++) {
          final x = 30 + (w - 60) * i / 5, y = 26.0;
          for (var k = 0; k < 3; k++) {
            final a = k * math.pi / 3;
            c.drawLine(Offset(x - math.cos(a) * 4, y - math.sin(a) * 4), Offset(x + math.cos(a) * 4, y + math.sin(a) * 4),
                Paint()..color = Palette.white..strokeWidth = 1.2);
          }
        }
      case FixtureKind.freezer:
        Sketch.shape(c, Sketch.rrect(2, h * .12, w - 2, h - 2, 14), Palette.white, seed: 5, highlight: false);
        Sketch.watercolor(c, Sketch.rrect(12, h * .18, w - 12, h - 20, 8), Palette.sky, seed: 6, highlight: false);
        for (var r = 1; r < rows; r++) {
          final y = h * .18 + (h * .82 - 20) * r / rows;
          Sketch.line(c, Offset(14, y), Offset(w - 14, y), seed: r, width: 1.2, color: Palette.blue);
        }
        Sketch.label(c, 'FROZEN', Offset(w / 2, h * .07), size: 18, color: Palette.deepBlue, maxWidth: w);
    }
  }
}

/// Glass doors over the fridge or the freezer lid. Animated by the caller.
class FridgeDoorPainter extends CustomPainter {
  const FridgeDoorPainter(this.open, {this.freezer = false});
  final double open; // 0 closed … 1 open
  final bool freezer;

  @override
  void paint(Canvas c, Size s) {
    if (open >= .99) return;
    final glass = Paint()..color = Palette.sky.withValues(alpha: .38 * (1 - open));
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = Palette.grey.withValues(alpha: 1 - open);
    if (freezer) {
      final lidH = s.height * .82 * (1 - open);
      final r = Rect.fromLTWH(8, s.height * .16, s.width - 16, lidH);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), glass);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), frame);
      for (var i = 1; i < 4; i++) {
        c.drawLine(Offset(r.left + r.width * i / 4 - 20, r.top + 10), Offset(r.left + r.width * i / 4 + 20, r.top + 40),
            Paint()..color = Colors.white.withValues(alpha: .5 * (1 - open))..strokeWidth = 3);
      }
    } else {
      final doors = 2;
      final dw = (s.width - 16) / doors;
      for (var i = 0; i < doors; i++) {
        final full = Rect.fromLTWH(8 + i * dw, 8, dw, s.height - 16);
        final width = full.width * (1 - open * .85);
        final r = i == 0 ? Rect.fromLTWH(full.left, full.top, width, full.height)
            : Rect.fromLTWH(full.right - width, full.top, width, full.height);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), glass);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), frame);
        final hx = i == 0 ? r.right - 14 : r.left + 14;
        c.drawLine(Offset(hx, s.height * .4), Offset(hx, s.height * .6),
            Paint()..color = Palette.graphite.withValues(alpha: (1 - open) * .7)..strokeWidth = 6..strokeCap = StrokeCap.round);
        c.drawLine(Offset(r.left + 20, r.top + 30), Offset(r.left + 50, r.top + 90),
            Paint()..color = Colors.white.withValues(alpha: .45 * (1 - open))..strokeWidth = 4);
      }
    }
  }

  @override
  bool shouldRepaint(FridgeDoorPainter old) => old.open != open || old.freezer != freezer;
}

// -------------------------------------------------------------- BAGS
class ShoppingBagPainter extends CachedArtPainter {
  const ShoppingBagPainter(this.color, {this.closed = false, this.title = ''});
  final Color color;
  final bool closed;
  final String title;
  @override
  String get cacheKey => 'bag:${color.toARGB32()}:$closed:$title';
  @override
  Size get designSize => const Size(100, 120);

  @override
  void paintArt(Canvas c) {
    Sketch.shadow(c, const Rect.fromLTRB(14, 108, 86, 118));
    final handle = Path()
      ..moveTo(32, 36)
      ..quadraticBezierTo(50, closed ? 2 : 10, 68, 36);
    Sketch.stroke(c, handle, width: 4, color: Palette.darken(color, .2));
    final body = closed
        ? Sketch.poly(const [Offset(16, 32), Offset(84, 32), Offset(88, 112), Offset(12, 112)])
        : Sketch.poly(const [Offset(14, 40), Offset(86, 40), Offset(88, 112), Offset(12, 112)]);
    Sketch.shape(c, body, color, seed: color.toARGB32());
    if (closed) {
      Sketch.shape(c, Sketch.poly(const [Offset(16, 32), Offset(84, 32), Offset(80, 44), Offset(20, 44)]),
          Palette.darken(color, .08), seed: 3, highlight: false);
    } else {
      Sketch.shape(c, Sketch.oval(50, 40, 36, 6), Palette.darken(color, .2), seed: 4, highlight: false);
    }
    if (title.isNotEmpty) {
      Sketch.shape(c, Sketch.rrect(24, 66, 76, 92, 6), Palette.white, seed: 5, width: 1.4, highlight: false);
      Sketch.label(c, title, const Offset(50, 79), size: 11, maxWidth: 50);
    }
    // heart logo
    final heart = Path()
      ..moveTo(50, 62)
      ..cubicTo(42, 56, 44, 50, 50, 54)
      ..cubicTo(56, 50, 58, 56, 50, 62)
      ..close();
    Sketch.shape(c, heart, Palette.tomato, seed: 6, width: 1, highlight: false);
  }
}

// --------------------------------------------------------- DELIVERY BOX
class DeliveryBoxPainter extends CachedArtPainter {
  const DeliveryBoxPainter({required this.tint, this.open = false, this.icon = ''});
  final Color tint;
  final bool open;
  final String icon;
  @override
  String get cacheKey => 'box:${tint.toARGB32()}:$open:$icon';

  @override
  void paintArt(Canvas c) {
    const card = Color(0xFFD9B48A);
    Sketch.shadow(c, const Rect.fromLTRB(8, 88, 92, 98));
    if (open) {
      Sketch.shape(c, Sketch.poly(const [Offset(10, 40), Offset(0, 22), Offset(40, 22), Offset(46, 40)]), Palette.darken(card, .05), seed: 1);
      Sketch.shape(c, Sketch.poly(const [Offset(54, 40), Offset(60, 22), Offset(100, 22), Offset(90, 40)]), Palette.darken(card, .05), seed: 2);
    }
    Sketch.shape(c, Sketch.rrect(8, 40, 92, 94, 3), card, seed: 3);
    if (!open) {
      Sketch.shape(c, Sketch.rrect(6, 30, 94, 44, 3), Palette.lighten(card, .05), seed: 4);
      Sketch.shape(c, Sketch.rrect(44, 30, 56, 94, 1), Palette.beige.withValues(alpha: .9), seed: 5, width: 1, highlight: false);
    } else {
      Sketch.shape(c, Sketch.rrect(10, 40, 90, 48, 2), Palette.darken(card, .3), seed: 6, highlight: false);
    }
    Sketch.shape(c, Sketch.rrect(20, 58, 80, 84, 6), tint, seed: 7, width: 1.4, highlight: false);
    if (icon.isNotEmpty) {
      Sketch.label(c, icon, const Offset(50, 71), size: 12, maxWidth: 58);
    }
    Sketch.line(c, const Offset(14, 52), const Offset(24, 52), seed: 8, width: 1);
    Sketch.line(c, const Offset(76, 52), const Offset(86, 52), seed: 9, width: 1);
  }
}

// ------------------------------------------------------------------ TRUCK
class TruckPainter extends CustomPainter {
  const TruckPainter({this.doorOpen = 0, this.wheelTurn = 0});
  final double doorOpen;
  final double wheelTurn;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 400, s.height / 220);
    Sketch.shadow(c, const Rect.fromLTRB(20, 200, 390, 216));
    // cargo box
    Sketch.shape(c, Sketch.rrect(120, 20, 390, 180, 10), Palette.cream, seed: 1);
    Sketch.shape(c, Sketch.rrect(130, 30, 380, 76, 8), Palette.green, seed: 2, highlight: false);
    Sketch.label(c, 'MY SUPERMARKET DELIVERIES', const Offset(255, 53), size: 17, maxWidth: 240, color: Palette.white);
    Sketch.label(c, 'fresh · friendly · fast', const Offset(255, 110), size: 16, maxWidth: 220);
    // cab
    final cab = Path()
      ..moveTo(10, 180)
      ..lineTo(10, 110)
      ..quadraticBezierTo(14, 80, 40, 66)
      ..lineTo(118, 60)
      ..lineTo(118, 180)
      ..close();
    Sketch.shape(c, cab, Palette.tomato, seed: 3);
    Sketch.shape(c, Sketch.poly(const [Offset(36, 104), Offset(52, 76), Offset(104, 72), Offset(104, 104)]), Palette.sky, seed: 4);
    Sketch.shape(c, Sketch.rrect(4, 150, 30, 166, 4), Palette.cheese, seed: 5, highlight: false);
    // rear door (opens to the right)
    if (doorOpen < .98) {
      final dw = 120 * (1 - doorOpen);
      Sketch.shape(c, Sketch.rrect(390 - dw, 84, 390, 176, 4), Palette.beige, seed: 6, highlight: false);
      Sketch.line(c, Offset(390 - dw + 10, 130), Offset(390 - dw + 22, 130), seed: 7, width: 3);
    } else {
      Sketch.watercolor(c, Sketch.rrect(272, 84, 388, 176, 4), Palette.darken(Palette.beige, .35), seed: 8, highlight: false);
    }
    for (final x in const [60.0, 300.0]) {
      c.save();
      c.translate(x, 186);
      c.rotate(wheelTurn);
      Sketch.shape(c, Sketch.circle(0, 0, 24), Palette.graphite, seed: x.toInt(), highlight: false);
      Sketch.shape(c, Sketch.circle(0, 0, 10), Palette.grey, seed: x.toInt() + 1, highlight: false);
      c.drawLine(const Offset(-8, 0), const Offset(8, 0), Paint()..color = Palette.graphite..strokeWidth = 2);
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(TruckPainter old) => old.doorOpen != doorOpen || old.wheelTurn != wheelTurn;
}

// ------------------------------------------------------------ RACKS
class StorageRackPainter extends SizedArtPainter {
  const StorageRackPainter(this.levels);
  final int levels;
  @override
  String get cacheKey => 'rack:$levels';
  @override
  void paintSized(Canvas c, Size s) {
    for (final x in [6.0, s.width - 14]) {
      Sketch.shape(c, Sketch.rrect(x, 4, x + 8, s.height - 4, 2), Palette.blue, seed: x.toInt(), highlight: false);
    }
    for (var i = 1; i <= levels; i++) {
      final y = s.height * i / levels - 8;
      Sketch.shape(c, Sketch.rrect(0, y, s.width, y + 10, 2), Palette.orange, seed: 10 + i, highlight: false);
    }
  }
}
