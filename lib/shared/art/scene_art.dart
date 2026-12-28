import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';
import 'deco_art.dart';
import 'store_look.dart';

void _sky(Canvas c, Size s, double groundY) {
  c.drawRect(
      Rect.fromLTWH(0, 0, s.width, groundY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.sky, Color(0xFFE6F2F4)],
        ).createShader(Rect.fromLTWH(0, 0, s.width, groundY)));
  final r = SketchRandom(5);
  for (var i = 0; i < 4; i++) {
    final x = s.width * (.08 + i * .26) + r.range(-30, 30);
    final y = s.height * (.08 + r.next() * .12);
    final cloud = Path();
    for (var k = 0; k < 4; k++) {
      cloud.addOval(Rect.fromCircle(center: Offset(x + k * s.width * .022, y + (k.isOdd ? -8 : 4)), radius: s.height * .035));
    }
    Sketch.watercolor(c, cloud, Palette.white, seed: i, highlight: false, rim: false);
  }
}

void _floor(Canvas c, Rect r, int style) {
  final base = switch (style) {
    1 => Palette.cream,
    2 => const Color(0xFFD9B58C),
    _ => const Color(0xFFE9DCCB),
  };
  c.drawRect(r, Paint()..color = base);
  final line = Paint()
    ..color = Palette.wood.withValues(alpha: .35)
    ..strokeWidth = 1.4;
  if (style == 1) {
    final tile = r.height / 3;
    for (var y = 0; y < 3; y++) {
      for (var x = 0; x * tile < r.width; x++) {
        if ((x + y).isEven) {
          c.drawRect(Rect.fromLTWH(r.left + x * tile, r.top + y * tile, tile, tile),
              Paint()..color = Palette.sky.withValues(alpha: .45));
        }
      }
    }
  } else if (style == 2) {
    for (var y = r.top; y < r.bottom; y += r.height / 5) {
      c.drawLine(Offset(r.left, y), Offset(r.right, y), line);
    }
    final rr = SketchRandom(8);
    for (var y = r.top; y < r.bottom; y += r.height / 5) {
      for (var i = 0; i < 6; i++) {
        final x = r.left + rr.next() * r.width;
        c.drawLine(Offset(x, y), Offset(x, y + r.height / 5), line);
      }
    }
  } else {
    for (var x = r.left; x < r.right; x += 90) {
      c.drawLine(Offset(x, r.top), Offset(x - 40, r.bottom), line);
    }
    c.drawLine(Offset(r.left, r.top + r.height * .45), Offset(r.right, r.top + r.height * .45), line);
  }
  Sketch.line(c, r.topLeft, r.topRight, seed: 4, width: 2.2);
}

// ------------------------------------------------------------ EXTERIOR
class ExteriorPainter extends SizedArtPainter {
  const ExteriorPainter(this.look);
  final StoreLook look;
  @override
  String get cacheKey => 'exterior:${look.key}';

  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final ground = h * .8;
    _sky(c, s, ground);
    // sun
    Sketch.watercolor(c, Sketch.circle(w * .9, h * .13, h * .07), Palette.sun, seed: 3);
    // hills & trees
    final hill = Path()
      ..moveTo(0, ground)
      ..quadraticBezierTo(w * .2, ground - h * .16, w * .45, ground)
      ..quadraticBezierTo(w * .75, ground - h * .2, w, ground - h * .04)
      ..lineTo(w, ground)
      ..close();
    Sketch.watercolor(c, hill, Palette.lighten(Palette.green, .1), seed: 2, highlight: false);
    for (final x in [w * .06, w * .94]) {
      Sketch.shape(c, Sketch.rrect(x - 8, ground - h * .16, x + 8, ground, 3), Palette.darkWood, seed: x.toInt());
      Sketch.shape(c, Sketch.circle(x, ground - h * .2, h * .08), Palette.leaf, seed: x.toInt() + 1);
    }
    // ground
    c.drawRect(Rect.fromLTWH(0, ground, w, h - ground), Paint()..color = const Color(0xFFD8CBB6));
    Sketch.line(c, Offset(0, ground), Offset(w, ground), seed: 9, width: 2);
    // building
    final bl = w * .16, br = w * .84;
    final top = look.secondFloor ? h * .14 : h * .28;
    Sketch.shape(c, Sketch.rrect(bl, top, br, ground, 10), Palette.beige, seed: 10, highlight: false);
    if (look.secondFloor) {
      Sketch.line(c, Offset(bl, h * .3), Offset(br, h * .3), seed: 11, width: 2);
      for (var i = 0; i < 5; i++) {
        final x = bl + (br - bl) * (.1 + i * .2);
        Sketch.shape(c, Sketch.rrect(x - 30, h * .17, x + 30, h * .27, 6), Palette.sky, seed: 12 + i);
        if (look.windowStars) Deco.windowStar(c, Offset(x, h * .22), 10);
      }
    }
    // roof edge
    Sketch.shape(c, Sketch.rrect(bl - 16, top - 14, br + 16, top + 10, 6), Palette.wood, seed: 20, highlight: false);
    // sign
    final signTop = (look.secondFloor ? h * .3 : top) + h * .02;
    Sketch.shape(c, Sketch.rrect(w * .3, signTop, w * .7, signTop + h * .1, 16), Palette.cream, seed: 21);
    // striped awning
    final aTop = signTop + h * .12, aBot = aTop + h * .07;
    const stripes = 14;
    for (var i = 0; i < stripes; i++) {
      final x0 = bl + (br - bl) * i / stripes, x1 = bl + (br - bl) * (i + 1) / stripes;
      final p = Path()
        ..moveTo(x0, aTop)
        ..lineTo(x1, aTop)
        ..lineTo(x1, aBot)
        ..quadraticBezierTo((x0 + x1) / 2, aBot + h * .03, x0, aBot)
        ..close();
      Sketch.watercolor(c, p, i.isEven ? Palette.tomato : Palette.white, seed: i, highlight: false);
    }
    Sketch.outline(c, Sketch.rrect(bl, aTop, br, aBot, 2), seed: 30, width: 2);
    // windows
    final wTop = aBot + h * .05;
    for (final x in [bl + (br - bl) * .05, bl + (br - bl) * .62]) {
      final wr = Rect.fromLTWH(x, wTop, (br - bl) * .33, ground - wTop - h * .06);
      Sketch.shape(c, Path()..addRRect(RRect.fromRectAndRadius(wr, const Radius.circular(8))), Palette.sky, seed: x.toInt());
      // shelves seen through the window
      for (var k = 1; k <= 2; k++) {
        final y = wr.top + wr.height * k / 3;
        Sketch.line(c, Offset(wr.left + 8, y), Offset(wr.right - 8, y), seed: k, width: 3, color: Palette.wood);
        for (var j = 0; j < 6; j++) {
          final cx = wr.left + 18 + j * (wr.width - 36) / 5;
          Sketch.watercolor(c, Sketch.circle(cx, y - 9, 7),
              [Palette.tomato, Palette.cheese, Palette.green, Palette.orange, Palette.purple, Palette.sky][(j + k) % 6],
              seed: j + k * 7, highlight: false);
        }
      }
      if (look.windowStars) {
        Deco.windowStar(c, Offset(wr.left + wr.width * .2, wr.top + 16), 12);
        Deco.windowStar(c, Offset(wr.right - 20, wr.top + 22), 9);
      }
    }
    // door
    final dl = w * .44, dr = w * .56;
    Sketch.shape(c, Sketch.rrect(dl, wTop - h * .01, dr, ground, 6), Palette.sky, seed: 40);
    Sketch.line(c, Offset((dl + dr) / 2, wTop), Offset((dl + dr) / 2, ground), seed: 41, width: 2);
    Sketch.label(c, 'OPEN', Offset((dl + dr) / 2, wTop + h * .05), size: h * .03, color: Palette.tomato);
    if (look.welcomeMat) {
      Sketch.shape(c, Sketch.rrect(dl - 10, ground + 4, dr + 10, ground + h * .04, 6), Palette.tomato, seed: 42);
    }
    if (look.bunting) Deco.bunting(c, Offset(bl, aTop - 6), Offset(br, aTop - 6), 16);
    if (look.flowers) {
      Deco.flowerPot(c, Offset(bl + 30, ground), h * .1);
      Deco.flowerPot(c, Offset(br - 30, ground), h * .1);
    }
    if (look.balloons) {
      Deco.balloonBunch(c, Offset(dl - 40, ground - h * .02), h * .16);
      Deco.balloonBunch(c, Offset(dr + 40, ground - h * .02), h * .16);
    }
    if (look.seasonal) Deco.seasonal(c, Offset(w * .91, ground), h * .14);
  }
}

// --------------------------------------------------------------- AISLE
class AisleBackgroundPainter extends SizedArtPainter {
  const AisleBackgroundPainter(this.tint, this.look);
  final Color tint;
  final StoreLook look;
  @override
  String get cacheKey => 'aisle:${tint.toARGB32()}:${look.key}';

  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final floorY = h * .86;
    c.drawRect(Offset.zero & s, Paint()..color = Palette.lighten(tint, .12));
    Sketch.hatch(c, Path()..addRect(Rect.fromLTWH(0, 0, w, floorY)), Palette.darken(tint, .1), spacing: 26, alpha: .12);
    // wainscot
    Sketch.watercolor(c, Path()..addRect(Rect.fromLTWH(0, floorY - h * .1, w, h * .1)), Palette.beige, seed: 3, highlight: false);
    Sketch.line(c, Offset(0, floorY - h * .1), Offset(w, floorY - h * .1), seed: 5, width: 1.6);
    // hanging lamps
    for (var i = 0; i < 4; i++) {
      final x = w * (.14 + i * .24);
      Sketch.line(c, Offset(x, 0), Offset(x, h * .05), seed: i, width: 1.4);
      final lamp = Path()
        ..moveTo(x - 22, h * .08)
        ..quadraticBezierTo(x, h * .02, x + 22, h * .08)
        ..close();
      Sketch.shape(c, lamp, Palette.cheese, seed: 10 + i);
      c.drawCircle(Offset(x, h * .09), h * .06,
          Paint()
            ..color = Palette.sun.withValues(alpha: .35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .04));
    }
    _floor(c, Rect.fromLTWH(0, floorY, w, h - floorY), look.floorStyle);
    if (look.bunting) Deco.bunting(c, Offset(0, h * .02), Offset(w, h * .02), 22);
    if (look.balloons) Deco.balloonBunch(c, Offset(w * .97, floorY), h * .22);
    if (look.flowers) Deco.flowerPot(c, Offset(w * .03, floorY + 6), h * .12);
    if (look.seasonal) Deco.seasonal(c, Offset(w * .985, floorY + 6), h * .1);
  }
}

// ------------------------------------------------------------ CHECKOUT
class CheckoutScenePainter extends SizedArtPainter {
  const CheckoutScenePainter(this.look);
  final StoreLook look;
  @override
  String get cacheKey => 'checkout_scene:${look.key}';

  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.drawRect(Offset.zero & s, Paint()..color = Palette.lighten(Palette.peach, .12));
    Sketch.hatch(c, Path()..addRect(Rect.fromLTWH(0, 0, w, h * .6)), Palette.peach, spacing: 30, alpha: .16);
    // big window with street view
    final win = Rect.fromLTWH(w * .3, h * .06, w * .4, h * .26);
    Sketch.shape(c, Path()..addRRect(RRect.fromRectAndRadius(win, const Radius.circular(10))), Palette.sky, seed: 2);
    Sketch.line(c, Offset(win.center.dx, win.top), Offset(win.center.dx, win.bottom), seed: 3, width: 2);
    Sketch.watercolor(c, Sketch.circle(win.left + win.width * .2, win.bottom - 10, win.height * .3), Palette.leaf, seed: 4, highlight: false);
    if (look.windowStars) Deco.windowStar(c, win.topRight + const Offset(-24, 24), 12);
    // checkout sign
    Sketch.shape(c, Sketch.rrect(w * .04, h * .06, w * .24, h * .16, 12), Palette.green, seed: 5);
    Sketch.label(c, 'CHECKOUT 1', Offset(w * .14, h * .11), size: h * .045, color: Palette.white, maxWidth: w * .2);
    if (look.secondCheckout) {
      Sketch.shape(c, Sketch.rrect(w * .76, h * .06, w * .96, h * .16, 12), Palette.purple, seed: 6);
      Sketch.label(c, 'CHECKOUT 2', Offset(w * .86, h * .11), size: h * .045, color: Palette.white, maxWidth: w * .2);
    }
    _floor(c, Rect.fromLTWH(0, h * .6, w, h * .4), look.floorStyle);
    if (look.bunting) Deco.bunting(c, Offset(0, h * .02), Offset(w, h * .02), 22);
    if (look.flowers) Deco.flowerPot(c, Offset(w * .97, h * .6), h * .14);
  }
}

// ----------------------------------------------------------- WAREHOUSE
class WarehouseScenePainter extends SizedArtPainter {
  const WarehouseScenePainter(this.look);
  final StoreLook look;
  @override
  String get cacheKey => 'warehouse_scene:${look.key}';

  @override
  void paintSized(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final floorY = h * .7;
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFE8DCCB));
    // bricks
    final brick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Palette.wood.withValues(alpha: .25);
    for (var row = 0; row * 26.0 < floorY; row++) {
      final y = row * 26.0;
      for (var x = (row.isOdd ? -30.0 : 0.0); x < w; x += 60) {
        c.drawRect(Rect.fromLTWH(x, y, 60, 26), brick);
      }
    }
    // roller door on the left (truck bay)
    final door = Rect.fromLTWH(w * .02, h * .1, w * .36, floorY - h * .1);
    Sketch.shape(c, Path()..addRRect(RRect.fromRectAndRadius(door, const Radius.circular(6))), Palette.grey, seed: 3, highlight: false);
    for (var y = door.top + 18; y < door.bottom; y += 18) {
      Sketch.line(c, Offset(door.left + 4, y), Offset(door.right - 4, y), seed: y.toInt(), width: 1, color: Palette.darken(Palette.grey, .2));
    }
    Sketch.shape(c, Sketch.rrect(door.left + 6, door.top + door.height * .55, door.right - 6, door.bottom, 4), Palette.sky, seed: 4, highlight: false);
    Sketch.label(c, 'TRUCK BAY', Offset(door.center.dx, door.top - h * .045), size: h * .05, color: Palette.graphite, maxWidth: door.width);
    // floor
    c.drawRect(Rect.fromLTWH(0, floorY, w, h - floorY), Paint()..color = const Color(0xFFCFC6BA));
    Sketch.line(c, Offset(0, floorY), Offset(w, floorY), seed: 6, width: 2.2);
    // safety stripes
    for (var x = 0.0; x < w * .4; x += 40) {
      final p = Sketch.poly([Offset(x, floorY + 8), Offset(x + 20, floorY + 8), Offset(x + 30, floorY + 20), Offset(x + 10, floorY + 20)]);
      Sketch.watercolor(c, p, Palette.cheese, seed: x.toInt(), highlight: false);
    }
    if (look.biggerWarehouse) {
      Sketch.shape(c, Sketch.rrect(w * .42, h * .05, w * .58, h * .13, 10), Palette.green, seed: 9);
      Sketch.label(c, 'BIG STORE ROOM', Offset(w * .5, h * .09), size: h * .035, color: Palette.white, maxWidth: w * .16);
    }
  }
}

// ----------------------------------------------------------------- MAP
class MapPaperPainter extends SizedArtPainter {
  const MapPaperPainter(this.look);
  final StoreLook look;
  @override
  String get cacheKey => 'map:${look.key}';
  @override
  void paintSized(Canvas c, Size s) {
    const PaperPainter(tint: Palette.cream, key: 'mapbg').paintSized(c, s);
    // dotted footpath linking departments
    final path = Path()
      ..moveTo(s.width * .02, s.height * .5)
      ..cubicTo(s.width * .3, s.height * .25, s.width * .6, s.height * .8, s.width * .98, s.height * .5);
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 22) {
        final t = m.getTangentForOffset(d);
        if (t != null) {
          c.drawCircle(t.position, 3.2, Paint()..color = Palette.wood.withValues(alpha: .45));
        }
      }
    }
    final r = SketchRandom(4);
    for (var i = 0; i < 10; i++) {
      final o = Offset(r.next() * s.width, r.next() * s.height);
      c.drawCircle(o, 2 + r.next() * 3, Paint()..color = Palette.green.withValues(alpha: .25));
    }
    if (look.secondFloor) {
      Sketch.label(c, 'Upstairs is open!', Offset(s.width * .5, s.height * .04), size: s.height * .04, maxWidth: s.width * .4);
    }
    // corner compass rose
    final cpos = Offset(s.width * .96, s.height * .9);
    Sketch.shape(c, Sketch.star(cpos, 22, .35), Palette.cheese, seed: 7);
    c.save();
    c.translate(cpos.dx, cpos.dy);
    c.rotate(math.pi / 4);
    Sketch.outline(c, Sketch.star(Offset.zero, 14, .35), seed: 8, width: 1);
    c.restore();
  }
}
