import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../domain/entities/product_definition.dart';

/// Hand-drawn product illustration (watercolour + pencil) for any product.
class ProductArt extends StatelessWidget {
  const ProductArt(this.product, {super.key, this.size = 72});
  final ProductDefinition product;
  final double size;

  @override
  Widget build(BuildContext context) => SketchArt(
        ProductPainter(product.productId, product.art),
        width: size,
        height: size,
      );
}

class ProductPainter extends CachedArtPainter {
  const ProductPainter(this.id, this.spec);
  final String id;
  final ProductArtSpec spec;

  @override
  String get cacheKey => 'product:$id';

  @override
  void paintArt(Canvas c) {
    final seed = seedOf(id);
    Sketch.shadow(c, const Rect.fromLTRB(18, 88, 82, 98));
    _ProductDrawer(c, spec, seed, id).draw();
  }
}

class _ProductDrawer {
  _ProductDrawer(this.c, this.s, this.seed, this.id);
  final Canvas c;
  final String id;
  final ProductArtSpec s;
  final int seed;
  static const w = 2.2;

  Color get p => s.primary;
  Color get q => s.secondary ?? Palette.darken(s.primary, .15);
  Color get a => s.accent ?? Palette.cheese;

  void shape(Path path, Color col, [int k = 0, bool hl = true]) =>
      Sketch.shape(c, path, col, seed: seed + k * 13, width: w, highlight: hl);
  void line(double x1, double y1, double x2, double y2,
          [int k = 0, double width = w, Color color = Palette.graphite]) =>
      Sketch.line(c, Offset(x1, y1), Offset(x2, y2),
          seed: seed + 100 + k, width: width, color: color);
  void label(String t, double x, double y, [double size = 11]) =>
      Sketch.label(c, t, Offset(x, y), size: size, maxWidth: 60);
  void leaf(double x, double y, double ang, [double len = 14, Color? col]) {
    c.save();
    c.translate(x, y);
    c.rotate(ang);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(len * .5, -len * .45, len, 0)
      ..quadraticBezierTo(len * .5, len * .45, 0, 0)
      ..close();
    shape(path, col ?? Palette.leaf, 7, false);
    c.restore();
  }

  void draw() {
    switch (s.shape) {
      case ArtShape.apple:
        final b = Path()
          ..moveTo(50, 34)
          ..cubicTo(62, 22, 88, 28, 86, 56)
          ..cubicTo(84, 80, 64, 94, 50, 88)
          ..cubicTo(36, 94, 16, 80, 14, 56)
          ..cubicTo(12, 28, 38, 22, 50, 34)
          ..close();
        shape(b, p);
        line(50, 34, 53, 18, 1, 3, Palette.darkWood);
        leaf(54, 24, -.4, 18, q);
      case ArtShape.orange:
        shape(Sketch.circle(50, 60, 34), p);
        final dot = Paint()..color = Palette.darken(p, .12).withValues(alpha: .5);
        final r = SketchRandom(seed);
        for (var i = 0; i < 26; i++) {
          final ang = r.next() * math.pi * 2, d = r.next() * 28;
          c.drawCircle(Offset(50 + math.cos(ang) * d, 60 + math.sin(ang) * d), .9, dot);
        }
        leaf(50, 27, -.5, 16, q);
      case ArtShape.banana:
        for (var i = 0; i < 3; i++) {
          c.save();
          c.translate(50, 30);
          c.rotate(-.35 + i * .3);
          final b = Path()
            ..moveTo(-4, 0)
            ..cubicTo(-30, 22, -16, 58, 20, 60)
            ..cubicTo(2, 50, 0, 26, 6, 2)
            ..close();
          shape(b, p, i);
          c.restore();
        }
        shape(Sketch.rrect(44, 18, 56, 32, 3), Palette.darkGreen, 5, false);
      case ArtShape.mango:
        final b = Path()
          ..moveTo(30, 40)
          ..cubicTo(40, 16, 84, 22, 84, 56)
          ..cubicTo(84, 86, 46, 96, 26, 80)
          ..cubicTo(14, 70, 20, 50, 30, 40)
          ..close();
        shape(b, p);
        Sketch.hatch(c, Sketch.oval(62, 66, 22, 18), q, spacing: 4, alpha: .4);
        leaf(38, 32, -2.2, 18, Palette.leaf);
      case ArtShape.grapes:
        line(50, 14, 50, 30, 1, 3, Palette.darkWood);
        leaf(52, 22, -.2, 20, q);
        const pts = [
          [38, 36], [52, 34], [64, 38], [32, 50], [46, 48], [60, 50], [70, 52],
          [40, 62], [54, 62], [64, 64], [46, 75], [58, 76], [52, 87],
        ];
        for (var i = 0; i < pts.length; i++) {
          shape(Sketch.circle(pts[i][0].toDouble(), pts[i][1].toDouble(), 8.5), p, i);
        }
      case ArtShape.watermelon:
        shape(Sketch.oval(50, 58, 42, 32), p);
        final stripe = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = Palette.darken(p, .15).withValues(alpha: .7);
        for (var i = -2; i <= 2; i++) {
          final path = Path()
            ..moveTo(50 + i * 14.0, 28)
            ..quadraticBezierTo(50 + i * 20.0, 58, 50 + i * 14.0, 88);
          c.drawPath(Sketch.wobble(path, seed: seed + i, amp: 1.5), stripe);
        }
        // a slice in front
        final slice = Path()
          ..moveTo(54, 92)
          ..arcToPoint(const Offset(92, 66), radius: const Radius.circular(30))
          ..close();
        shape(slice, q, 3);
        for (final pt in const [[70, 80], [78, 74], [64, 86]]) {
          c.drawOval(Rect.fromCenter(center: Offset(pt[0] + 0.0, pt[1] + 0.0), width: 3, height: 4.5),
              Paint()..color = Palette.graphite);
        }
      case ArtShape.strawberry:
        shape(Sketch.rrect(14, 60, 86, 94, 6), Palette.white, 9, false);
        for (var i = 0; i < 3; i++) {
          final x = 30.0 + i * 20, y = i == 1 ? 46.0 : 52.0;
          final b = Path()
            ..moveTo(x - 13, y - 6)
            ..quadraticBezierTo(x, y - 12, x + 13, y - 6)
            ..quadraticBezierTo(x + 10, y + 16, x, y + 22)
            ..quadraticBezierTo(x - 10, y + 16, x - 13, y - 6)
            ..close();
          shape(b, p, i);
          final seedP = Paint()..color = Palette.cheese;
          for (var k = 0; k < 6; k++) {
            c.drawCircle(Offset(x - 6 + (k % 3) * 6, y + (k ~/ 3) * 8), 1, seedP);
          }
          leaf(x - 8, y - 8, -.3, 9, q);
          leaf(x + 1, y - 10, .2, 9, q);
        }
        label('BERRIES', 50, 80, 11);
      case ArtShape.carrot:
        for (var i = 0; i < 2; i++) {
          c.save();
          c.translate(i * 16.0 - 6, i * 4.0);
          final b = Path()
            ..moveTo(40, 30)
            ..quadraticBezierTo(52, 26, 60, 32)
            ..quadraticBezierTo(56, 66, 46, 92)
            ..quadraticBezierTo(36, 60, 40, 30)
            ..close();
          shape(b, p, i);
          for (var k = 0; k < 4; k++) {
            line(43, 42.0 + k * 11, 49, 43.0 + k * 11, k, 1.2);
          }
          leaf(48, 30, -2.0, 16, q);
          leaf(50, 30, -1.2, 18, q);
          c.restore();
        }
      case ArtShape.tomato:
        shape(Sketch.oval(50, 60, 36, 30), p);
        final star = Sketch.star(const Offset(50, 33), 13, .35);
        shape(star, q, 2, false);
      case ArtShape.potato:
        final b = Path()
          ..moveTo(20, 60)
          ..cubicTo(16, 36, 50, 34, 66, 38)
          ..cubicTo(88, 42, 90, 66, 78, 78)
          ..cubicTo(64, 92, 26, 88, 20, 60)
          ..close();
        shape(b, p);
        final eye = Paint()..color = Palette.darken(p, .25);
        for (final pt in const [[34, 56], [56, 50], [70, 64], [46, 72]]) {
          c.drawCircle(Offset(pt[0] + 0.0, pt[1] + 0.0), 1.6, eye);
        }
      case ArtShape.onion:
        final b = Path()
          ..moveTo(50, 24)
          ..cubicTo(58, 40, 86, 46, 82, 70)
          ..cubicTo(78, 92, 22, 92, 18, 70)
          ..cubicTo(14, 46, 42, 40, 50, 24)
          ..close();
        shape(b, p);
        for (var k = -1; k <= 1; k++) {
          final path = Path()
            ..moveTo(50, 30)
            ..quadraticBezierTo(50 + k * 26.0, 60, 50 + k * 8.0, 88);
          Sketch.stroke(c, path, seed: seed + k, width: 1.2, color: q);
        }
        line(50, 24, 50, 14, 3, 2, Palette.darkWood);
      case ArtShape.cabbage:
        shape(Sketch.circle(50, 60, 34), p);
        shape(Sketch.circle(50, 62, 24), Palette.lighten(p, .08), 2);
        for (var k = -1; k <= 1; k++) {
          final path = Path()
            ..moveTo(50, 40)
            ..quadraticBezierTo(50 + k * 18.0, 62, 50 + k * 22.0, 84);
          Sketch.stroke(c, path, seed: seed + k, width: 1.3, color: Palette.darkGreen);
        }
      case ArtShape.capsicum:
        final b = Path()
          ..moveTo(26, 40)
          ..cubicTo(30, 28, 70, 28, 74, 40)
          ..cubicTo(84, 58, 78, 86, 66, 90)
          ..cubicTo(58, 94, 54, 86, 50, 90)
          ..cubicTo(46, 86, 42, 94, 34, 90)
          ..cubicTo(22, 86, 16, 58, 26, 40)
          ..close();
        shape(b, p);
        line(50, 50, 50, 86, 2, 1.2);
        shape(Sketch.rrect(44, 22, 56, 36, 4), q, 3, false);
      case ArtShape.cucumber:
        c.save();
        c.translate(50, 60);
        c.rotate(-.5);
        shape(Sketch.rrect(-40, -11, 40, 11, 11), p);
        final bump = Paint()..color = Palette.lighten(p, .2);
        for (var i = -3; i <= 3; i++) {
          c.drawCircle(Offset(i * 10.0, (i.isEven ? -4 : 4)), 1.4, bump);
        }
        c.restore();
      case ArtShape.pumpkin:
        for (var i = -1; i <= 1; i++) {
          shape(Sketch.oval(50 + i * 16.0, 62, i == 0 ? 20 : 22, 28), p, i + 2);
        }
        shape(Sketch.rrect(46, 26, 54, 38, 3), q, 4, false);
      case ArtShape.loaf:
        final b = Path()
          ..moveTo(12, 86)
          ..lineTo(12, 50)
          ..cubicTo(12, 26, 88, 26, 88, 50)
          ..lineTo(88, 86)
          ..close();
        shape(b, p);
        for (var i = 0; i < 3; i++) {
          line(30.0 + i * 18, 38, 38.0 + i * 18, 48, i, 2, Palette.crust);
        }
      case ArtShape.buns:
        shape(Sketch.rrect(10, 62, 90, 94, 8), Palette.sky.withValues(alpha: .5), 8, false);
        for (var i = 0; i < 3; i++) {
          final x = 28.0 + i * 22;
          shape(Sketch.oval(x, 60, 15, 12), p, i);
          final sesame = Paint()..color = Palette.white;
          c.drawOval(Rect.fromCenter(center: Offset(x - 4, 54), width: 3, height: 1.6), sesame);
          c.drawOval(Rect.fromCenter(center: Offset(x + 4, 56), width: 3, height: 1.6), sesame);
        }
        label('BUNS', 50, 80);
      case ArtShape.croissant:
        for (var i = -2; i <= 2; i++) {
          final rad = i.abs() == 2 ? 10.0 : (i.abs() == 1 ? 14.0 : 17.0);
          shape(Sketch.oval(50 + i * 14.0, 62 - (2 - i.abs()) * 4.0, rad * .8, rad), p, i + 3);
        }
      case ArtShape.muffin:
        final cup = Sketch.poly(const [Offset(26, 56), Offset(74, 56), Offset(66, 92), Offset(34, 92)]);
        shape(cup, q, 1);
        for (var i = 0; i < 4; i++) {
          line(36.0 + i * 9, 58, 38.0 + i * 8, 90, i, 1.2);
        }
        shape(Sketch.oval(50, 50, 30, 20), p, 2);
        final chip = Paint()..color = Palette.darken(p, .2);
        for (final pt in const [[40, 46], [56, 42], [62, 52], [46, 56]]) {
          c.drawCircle(Offset(pt[0] + 0.0, pt[1] + 0.0), 2, chip);
        }
      case ArtShape.cookies:
        shape(Sketch.rrect(16, 36, 84, 94, 6), Palette.beige, 9, false);
        for (var i = 0; i < 3; i++) {
          final y = 80.0 - i * 13;
          shape(Sketch.oval(50, y, 26, 9), p, i);
          final chip = Paint()..color = q;
          c.drawCircle(Offset(42, y - 1), 1.8, chip);
          c.drawCircle(Offset(56, y + 1), 1.8, chip);
        }
      case ArtShape.donut:
        final ring = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: const Offset(50, 60), radius: 34))
          ..addOval(Rect.fromCircle(center: const Offset(50, 60), radius: 11));
        shape(ring, p);
        final icing = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: const Offset(50, 58), radius: 28))
          ..addOval(Rect.fromCircle(center: const Offset(50, 58), radius: 13));
        shape(icing, q, 2, false);
        _sprinkles(50, 58, 24);
      case ArtShape.cupcake:
        final cup = Sketch.poly(const [Offset(28, 60), Offset(72, 60), Offset(64, 94), Offset(36, 94)]);
        shape(cup, q, 1);
        for (var i = 0; i < 4; i++) {
          line(37.0 + i * 9, 62, 40.0 + i * 7, 92, i, 1.2);
        }
        shape(Sketch.oval(50, 54, 26, 13), p, 2);
        shape(Sketch.oval(50, 42, 18, 11), p, 3);
        shape(Sketch.circle(50, 28, 6), Palette.tomato, 4);
        _sprinkles(50, 48, 16);
      case ArtShape.cake:
        shape(Sketch.rrect(14, 58, 86, 92, 6), p);
        shape(Sketch.rrect(14, 54, 86, 66, 6), q, 2, false);
        shape(Sketch.rrect(24, 34, 76, 58, 6), p, 3);
        shape(Sketch.rrect(24, 32, 76, 40, 5), q, 4, false);
        for (var i = 0; i < 3; i++) {
          final x = 36.0 + i * 14;
          shape(Sketch.rrect(x - 2, 16, x + 2, 32, 1), Palette.sky, 5 + i, false);
          shape(Sketch.oval(x, 12, 2.5, 4), Palette.cheese, 9 + i, false);
        }
        _sprinkles(50, 76, 30);
      case ArtShape.carton:
        final small = id == 'cream';
        final top = small ? 34.0 : 20.0;
        final body = Sketch.rrect(28, top + 14, 72, 94, 3);
        shape(body, p);
        final roof = Sketch.poly([Offset(28, top + 14), Offset(36, top), Offset(64, top), Offset(72, top + 14)]);
        shape(roof, Palette.lighten(p, .05), 2);
        shape(Sketch.rrect(44, top - 6, 56, top + 2, 2), q, 3, false);
        shape(Sketch.rrect(28, top + 40, 72, top + 62, 2), q, 4, false);
        if (s.label != null) label(s.label!, 50, top + 51, small ? 10 : 11);
      case ArtShape.bottle:
        final body = Path()
          ..moveTo(42, 14)
          ..lineTo(58, 14)
          ..lineTo(58, 26)
          ..cubicTo(72, 32, 72, 40, 72, 48)
          ..lineTo(72, 90)
          ..quadraticBezierTo(72, 94, 68, 94)
          ..lineTo(32, 94)
          ..quadraticBezierTo(28, 94, 28, 90)
          ..lineTo(28, 48)
          ..cubicTo(28, 40, 28, 32, 42, 26)
          ..close();
        shape(body, p);
        shape(Sketch.rrect(41, 8, 59, 18, 3), q, 2, false);
        shape(Sketch.rrect(28, 54, 72, 78, 2), q, 3, false);
        if (s.label != null) {
          Sketch.label(c, s.label!, const Offset(50, 66),
              size: 10,
              color: q.computeLuminance() > .6 ? Palette.graphite : Palette.white,
              maxWidth: 44);
        }
      case ArtShape.jar:
        shape(Sketch.rrect(26, 36, 74, 94, 10), p);
        shape(Sketch.rrect(24, 24, 76, 38, 4), q, 2);
        shape(Sketch.rrect(30, 54, 70, 78, 4), Palette.white, 3, false);
        if (s.label != null) label(s.label!, 50, 66, 10);
        if (id == 'jam' || id == 'honey') {
          // cloth lid top
          final cloth = Path()
            ..moveTo(20, 30)
            ..quadraticBezierTo(50, 14, 80, 30)
            ..lineTo(76, 36)
            ..lineTo(24, 36)
            ..close();
          shape(cloth, id == 'jam' ? Palette.tomato : Palette.cheese, 4, false);
        }
      case ArtShape.tub:
        final body = Sketch.poly(const [Offset(22, 44), Offset(78, 44), Offset(72, 92), Offset(28, 92)]);
        shape(body, p);
        shape(Sketch.oval(50, 42, 30, 8), q, 2);
        if (s.label != null) label(s.label!, 50, 68, 10);
      case ArtShape.block:
        shape(Sketch.rrect(14, 48, 86, 88, 6), p);
        shape(Sketch.rrect(14, 58, 86, 76, 2), q, 2, false);
        if (s.label != null) label(s.label!, 50, 67, 10);
      case ArtShape.wedge:
        final top = Sketch.poly(const [Offset(14, 54), Offset(86, 40), Offset(86, 54)]);
        final front = Sketch.poly(const [Offset(14, 54), Offset(86, 54), Offset(86, 86), Offset(14, 86)]);
        shape(front, p);
        shape(top, Palette.lighten(p, .08), 2);
        final hole = Palette.darken(p, .12);
        for (final pt in const [[30, 68, 6], [56, 74, 4], [72, 64, 5], [44, 80, 3]]) {
          shape(Sketch.circle(pt[0] + 0.0, pt[1] + 0.0, pt[2] + 0.0), hole, pt[0], false);
        }
      case ArtShape.box:
        shape(Sketch.rrect(24, 16, 76, 94, 3), p);
        shape(Sketch.poly(const [Offset(76, 16), Offset(84, 22), Offset(84, 90), Offset(76, 94)]),
            Palette.darken(p, .12), 2, false);
        shape(Sketch.rrect(30, 40, 70, 64, 4), q, 3, false);
        if (s.label != null) {
          Sketch.label(c, s.label!, const Offset(50, 52), size: 9, maxWidth: 40);
        }
        if (id == 'cereal') {
          shape(Sketch.oval(50, 80, 14, 7), Palette.white, 5, false);
          for (var i = 0; i < 4; i++) {
            c.drawCircle(Offset(42 + i * 5.0, 78), 2.2, Paint()..color = Palette.cheese);
          }
        } else if (id == 'pasta') {
          for (var i = 0; i < 3; i++) {
            shape(Sketch.rrect(34.0 + i * 11, 72, 40.0 + i * 11, 86, 2), Palette.cheese, 6 + i, false);
          }
        } else if (id == 'frozen_fries') {
          for (var i = 0; i < 5; i++) {
            shape(Sketch.rrect(32.0 + i * 7, 22, 36.0 + i * 7, 38, 1), Palette.banana, 6 + i, false);
          }
        } else {
          for (var i = 0; i < 2; i++) {
            shape(Sketch.circle(40.0 + i * 20, 80, 7), Palette.cheese, 6 + i, false);
          }
        }
      case ArtShape.sack:
        final body = Path()
          ..moveTo(26, 30)
          ..lineTo(74, 30)
          ..cubicTo(84, 50, 86, 84, 76, 94)
          ..lineTo(24, 94)
          ..cubicTo(14, 84, 16, 50, 26, 30)
          ..close();
        shape(body, p);
        final top = Path()
          ..moveTo(26, 30)
          ..lineTo(30, 18)
          ..lineTo(38, 24)
          ..lineTo(46, 16)
          ..lineTo(54, 24)
          ..lineTo(62, 16)
          ..lineTo(70, 24)
          ..lineTo(74, 30)
          ..close();
        shape(top, Palette.lighten(p, .04), 2, false);
        shape(Sketch.rrect(28, 52, 72, 74, 4), q, 3, false);
        if (s.label != null) label(s.label!, 50, 63, 10);
      case ArtShape.canister:
        shape(Sketch.rrect(30, 22, 70, 94, 6), p);
        shape(Sketch.rrect(28, 14, 72, 26, 4), q, 2);
        for (var i = 0; i < 3; i++) {
          c.drawCircle(Offset(42.0 + i * 8, 20), 1.4, Paint()..color = Palette.graphite);
        }
        if (s.label != null) label(s.label!, 50, 60, 11);
      case ArtShape.chocolate:
        c.save();
        c.translate(50, 58);
        c.rotate(-.25);
        shape(Sketch.rrect(-38, -18, 38, 18, 3), p);
        shape(Sketch.rrect(-10, -18, 38, 18, 3), q, 2, false);
        for (var i = 0; i < 3; i++) {
          line(-36, -9.0 + i * 9, -12, -9.0 + i * 9, i, 1.0, Palette.darken(p, .2));
        }
        Sketch.label(c, 'CHOC', const Offset(14, 0), size: 10, color: Palette.white);
        c.restore();
      case ArtShape.candy:
        for (var i = 0; i < 3; i++) {
          final cx = 30.0 + i * 20, cy = 48.0 + (i == 1 ? -8 : 12);
          final col = i == 1 ? q : p;
          shape(Sketch.poly([Offset(cx - 18, cy - 7), Offset(cx - 9, cy), Offset(cx - 18, cy + 7)]), col, i + 4, false);
          shape(Sketch.poly([Offset(cx + 18, cy - 7), Offset(cx + 9, cy), Offset(cx + 18, cy + 7)]), col, i + 7, false);
          shape(Sketch.circle(cx, cy, 10), col, i);
          line(cx - 6, cy - 4, cx + 4, cy + 6, i, 1.2, Palette.white);
        }
        // lollipop
        line(78, 90, 72, 60, 9, 2.4, Palette.white);
        shape(Sketch.circle(72, 56, 10), Palette.cheese, 11);
      case ArtShape.jelly:
        shape(Sketch.oval(50, 90, 36, 6), Palette.white, 5, false);
        final b = Path()
          ..moveTo(20, 88)
          ..cubicTo(18, 40, 30, 30, 50, 30)
          ..cubicTo(70, 30, 82, 40, 80, 88)
          ..close();
        shape(b, p);
        for (var i = 0; i < 3; i++) {
          line(30.0 + i * 20, 34, 30.0 + i * 20, 86, i, 1.0, Palette.lighten(p, .15));
        }
        shape(Sketch.circle(50, 26, 6), Palette.tomato, 3);
      case ArtShape.cerealBar:
        for (var i = 0; i < 2; i++) {
          c.save();
          c.translate(50, 50.0 + i * 22);
          c.rotate(-.15 + i * .2);
          shape(Sketch.rrect(-36, -10, 36, 10, 4), i == 0 ? q : p, i);
          final oat = Paint()..color = Palette.cheese.withValues(alpha: .8);
          for (var k = 0; k < 8; k++) {
            c.drawOval(Rect.fromCenter(center: Offset(-28.0 + k * 8, (k.isEven ? -3 : 3)), width: 4, height: 2.5), oat);
          }
          c.restore();
        }
      case ArtShape.chips:
        final body = Path()
          ..moveTo(26, 22)
          ..lineTo(74, 22)
          ..cubicTo(82, 50, 82, 70, 74, 94)
          ..lineTo(26, 94)
          ..cubicTo(18, 70, 18, 50, 26, 22)
          ..close();
        shape(body, p);
        for (final y in const [18.0, 90.0]) {
          final zig = Path()..moveTo(24, y);
          for (var i = 0; i <= 10; i++) {
            zig.lineTo(24 + i * 5.2, y + (i.isEven ? 0 : 6));
          }
          zig
            ..lineTo(76, y + 6)
            ..lineTo(24, y + 6)
            ..close();
          shape(zig, Palette.darken(p, .08), y.toInt(), false);
        }
        if (id == 'popcorn') {
          for (var i = 0; i < 6; i++) {
            shape(Sketch.circle(34.0 + (i % 3) * 16, 64.0 + (i ~/ 3) * 12, 7), Palette.white, i + 3, false);
          }
        } else {
          shape(Sketch.oval(50, 70, 16, 10), Palette.banana, 3, false);
        }
        shape(Sketch.rrect(30, 34, 70, 50, 4), q, 9, false);
        if (s.label != null) label(s.label!, 50, 42, 10);
      case ArtShape.tube:
        c.save();
        c.translate(50, 60);
        c.rotate(-.3);
        final body = Path()
          ..moveTo(-34, -12)
          ..lineTo(26, -16)
          ..lineTo(26, 16)
          ..lineTo(-34, 12)
          ..close();
        shape(body, p);
        shape(Sketch.rrect(26, -8, 38, 8, 2), q, 2, false);
        shape(Sketch.rrect(-24, -6, 16, 6, 3), q, 3, false);
        c.restore();
        // the box behind
      case ArtShape.toothbrush:
        for (var i = 0; i < 2; i++) {
          c.save();
          c.translate(42.0 + i * 16, 58);
          c.rotate(.35 - i * .1);
          shape(Sketch.rrect(-5, -36, 5, 36, 5), i == 0 ? p : Palette.pink, i);
          shape(Sketch.rrect(-6, -40, 6, -22, 2), Palette.white, 4 + i, false);
          for (var k = 0; k < 4; k++) {
            line(-4, -38.0 + k * 4, 4, -38.0 + k * 4, k, .8, Palette.sky);
          }
          c.restore();
        }
      case ArtShape.soap:
        shape(Sketch.rrect(16, 50, 84, 88, 14), p);
        Sketch.label(c, 'SOAP', const Offset(50, 69), size: 12, color: Palette.white);
        for (final pt in const [[30, 40, 7], [46, 30, 5], [64, 38, 9], [78, 26, 4]]) {
          shape(Sketch.circle(pt[0] + 0.0, pt[1] + 0.0, pt[2] + 0.0), q.withValues(alpha: .5), pt[0], true);
        }
      case ArtShape.towel:
        for (var i = 0; i < 3; i++) {
          shape(Sketch.rrect(14, 76.0 - i * 18, 86, 94.0 - i * 18, 6), i.isEven ? p : q, i);
          line(18, 85.0 - i * 18, 82, 85.0 - i * 18, i, 1, Palette.darken(p, .15));
        }
      case ArtShape.spray:
        shape(Sketch.rrect(30, 40, 70, 94, 8), p);
        shape(Sketch.rrect(38, 22, 58, 42, 3), q, 2);
        shape(Sketch.poly(const [Offset(38, 22), Offset(22, 22), Offset(22, 30), Offset(38, 32)]), q, 3);
        line(56, 32, 66, 50, 4, 2);
        shape(Sketch.rrect(34, 56, 66, 80, 3), Palette.white, 5, false);
        Sketch.label(c, 'CLEAN', const Offset(50, 68), size: 9);
        c.drawCircle(const Offset(14, 22), 2, Paint()..color = Palette.sky);
        c.drawCircle(const Offset(10, 28), 1.5, Paint()..color = Palette.sky);
      case ArtShape.brush:
        shape(Sketch.rrect(14, 44, 86, 62, 6), q);
        for (var i = 0; i < 12; i++) {
          line(18.0 + i * 6, 62, 18.0 + i * 6, 82, i, 2.2, p);
        }
        shape(Sketch.rrect(36, 32, 64, 46, 6), Palette.darken(q, .1), 2);
      case ArtShape.tissues:
        shape(Sketch.rrect(14, 48, 86, 92, 4), p);
        shape(Sketch.oval(50, 50, 16, 4), Palette.darken(p, .1), 2, false);
        final t = Path()
          ..moveTo(38, 50)
          ..quadraticBezierTo(34, 26, 46, 22)
          ..quadraticBezierTo(54, 30, 64, 24)
          ..quadraticBezierTo(66, 40, 62, 50)
          ..close();
        shape(t, q, 3);
        for (var i = 0; i < 3; i++) {
          shape(Sketch.circle(30.0 + i * 20, 72, 5), Palette.white, 4 + i, false);
        }
      case ArtShape.teddy:
        shape(Sketch.circle(32, 26, 9), p, 1);
        shape(Sketch.circle(68, 26, 9), p, 2);
        shape(Sketch.oval(50, 74, 26, 22), p, 3);
        shape(Sketch.circle(24, 66, 9), p, 4);
        shape(Sketch.circle(76, 66, 9), p, 5);
        shape(Sketch.circle(34, 90, 9), p, 6);
        shape(Sketch.circle(66, 90, 9), p, 7);
        shape(Sketch.oval(50, 76, 14, 12), Palette.lighten(p, .15), 8, false);
        shape(Sketch.circle(50, 40, 20), p, 9);
        shape(Sketch.oval(50, 46, 9, 7), Palette.lighten(p, .15), 10, false);
        _eyes(43, 36, 57, 36, 2.4);
        c.drawOval(Rect.fromCenter(center: const Offset(50, 44), width: 5, height: 3.5),
            Paint()..color = Palette.graphite);
        shape(Sketch.poly(const [Offset(36, 58), Offset(50, 62), Offset(64, 58), Offset(64, 66), Offset(50, 62), Offset(36, 66)]), q, 11, false);
      case ArtShape.car:
        final body = Path()
          ..moveTo(10, 74)
          ..lineTo(10, 58)
          ..quadraticBezierTo(12, 52, 22, 52)
          ..lineTo(32, 36)
          ..quadraticBezierTo(36, 32, 44, 32)
          ..lineTo(64, 32)
          ..quadraticBezierTo(70, 32, 74, 38)
          ..lineTo(80, 52)
          ..quadraticBezierTo(90, 54, 90, 62)
          ..lineTo(90, 74)
          ..close();
        shape(body, p);
        shape(Sketch.poly(const [Offset(36, 50), Offset(42, 38), Offset(54, 38), Offset(54, 50)]), q, 2, false);
        shape(Sketch.poly(const [Offset(58, 50), Offset(58, 38), Offset(68, 38), Offset(74, 50)]), q, 3, false);
        shape(Sketch.circle(28, 78, 10), Palette.graphite, 4, false);
        shape(Sketch.circle(72, 78, 10), Palette.graphite, 5, false);
        c.drawCircle(const Offset(28, 78), 4, Paint()..color = Palette.grey);
        c.drawCircle(const Offset(72, 78), 4, Paint()..color = Palette.grey);
        shape(Sketch.circle(86, 62, 3), Palette.cheese, 6, false);
      case ArtShape.doll:
        shape(Sketch.poly(const [Offset(50, 46), Offset(78, 92), Offset(22, 92)]), p, 1);
        shape(Sketch.circle(50, 32, 15), Palette.peach, 2);
        final hair = Path()
          ..moveTo(34, 34)
          ..cubicTo(32, 12, 68, 12, 66, 34)
          ..quadraticBezierTo(58, 22, 50, 24)
          ..quadraticBezierTo(42, 22, 34, 34)
          ..close();
        shape(hair, Palette.chocolate, 3);
        shape(Sketch.circle(32, 40, 6), Palette.chocolate, 4);
        shape(Sketch.circle(68, 40, 6), Palette.chocolate, 5);
        _eyes(45, 33, 55, 33, 1.8);
        _smile(50, 38, 4);
        _cheeks(41, 38, 59, 38);
        shape(Sketch.circle(50, 64, 4), Palette.cheese, 6, false);
      case ArtShape.blocks:
        final cols = [p, q, a];
        const letters = ['A', 'B', 'C'];
        final pos = const [Offset(18, 60), Offset(52, 60), Offset(35, 28)];
        for (var i = 0; i < 3; i++) {
          final o = pos[i];
          shape(Sketch.rrect(o.dx, o.dy, o.dx + 32, o.dy + 32, 3), cols[i], i);
          Sketch.label(c, letters[i], o + const Offset(16, 16), size: 18, color: Palette.white);
        }
      case ArtShape.puzzle:
        shape(Sketch.rrect(14, 30, 86, 92, 4), q);
        final piece = Path()
          ..moveTo(30, 44)
          ..lineTo(44, 44)
          ..arcToPoint(const Offset(56, 44), radius: const Radius.circular(6))
          ..lineTo(70, 44)
          ..lineTo(70, 56)
          ..arcToPoint(const Offset(70, 68), radius: const Radius.circular(6))
          ..lineTo(70, 80)
          ..lineTo(30, 80)
          ..close();
        shape(piece, p, 2);
        shape(Sketch.circle(50, 62, 7), Palette.cheese, 3, false);
      case ArtShape.crayons:
        final cols = [Palette.tomato, Palette.cheese, Palette.green, Palette.blue, Palette.purple];
        for (var i = 0; i < 5; i++) {
          final x = 26.0 + i * 12;
          shape(Sketch.rrect(x - 4, 22, x + 4, 60, 1), cols[i], i, false);
          shape(Sketch.poly([Offset(x - 4, 22), Offset(x, 12), Offset(x + 4, 22)]), cols[i], i + 5, false);
        }
        shape(Sketch.rrect(16, 44, 84, 94, 4), p, 10);
        Sketch.label(c, 'CRAYONS', const Offset(50, 70), size: 11);
      case ArtShape.book:
        shape(Sketch.rrect(22, 14, 82, 92, 3), p);
        shape(Sketch.rrect(16, 14, 26, 92, 2), Palette.darken(p, .15), 2);
        shape(Sketch.star(const Offset(54, 42), 13), q, 3);
        shape(Sketch.rrect(32, 64, 74, 76, 3), Palette.white, 4, false);
        Sketch.label(c, 'STORY', const Offset(53, 70), size: 9);
      case ArtShape.pencils:
        for (var i = 0; i < 3; i++) {
          c.save();
          c.translate(36.0 + i * 14, 58);
          c.rotate(-.2 + i * .2);
          shape(Sketch.rrect(-5, -26, 5, 30, 1), i == 1 ? q : p, i);
          shape(Sketch.poly(const [Offset(-5, -26), Offset(0, -40), Offset(5, -26)]), Palette.peach, i + 4, false);
          c.drawCircle(const Offset(0, -38), 1.5, Paint()..color = Palette.graphite);
          shape(Sketch.rrect(-5, 30, 5, 38, 2), Palette.pink, i + 8, false);
          c.restore();
        }
      case ArtShape.notebook:
        shape(Sketch.rrect(24, 14, 82, 92, 4), p);
        for (var i = 0; i < 8; i++) {
          shape(Sketch.circle(24, 20.0 + i * 9.5, 3.4), Palette.grey, i, false);
        }
        shape(Sketch.rrect(36, 36, 72, 54, 3), q, 2, false);
        line(40, 45, 68, 45, 2, 1);
      case ArtShape.eraser:
        c.save();
        c.translate(50, 62);
        c.rotate(-.3);
        shape(Sketch.rrect(-32, -14, 32, 14, 5), p);
        shape(Sketch.rrect(4, -14, 32, 14, 5), q, 2, false);
        c.restore();
      case ArtShape.schoolbag:
        final strap = Path()
          ..moveTo(34, 30)
          ..cubicTo(34, 10, 66, 10, 66, 30);
        Sketch.stroke(c, strap, seed: seed, width: 4, color: Palette.darken(p, .2));
        shape(Sketch.rrect(20, 26, 80, 94, 12), p);
        shape(Sketch.rrect(28, 58, 72, 88, 8), q, 2);
        line(28, 66, 72, 66, 3, 1.4);
        shape(Sketch.circle(50, 42, 5), Palette.cheese, 4, false);
      case ArtShape.balloons:
        final cols = [p, q, a];
        const centers = [Offset(32, 36), Offset(56, 26), Offset(70, 46)];
        for (var i = 0; i < 3; i++) {
          final cc = centers[i];
          final string = Path()
            ..moveTo(cc.dx, cc.dy + 16)
            ..quadraticBezierTo(cc.dx + 6, 74, 52, 94);
          Sketch.stroke(c, string, seed: seed + i, width: 1.1);
          shape(Sketch.oval(cc.dx, cc.dy, 13, 16), cols[i], i);
        }
      case ArtShape.candles:
        shape(Sketch.rrect(16, 64, 84, 94, 4), Palette.white, 9);
        final cols = [p, q, Palette.cheese, Palette.green];
        for (var i = 0; i < 4; i++) {
          final x = 28.0 + i * 15;
          shape(Sketch.rrect(x - 4, 26, x + 4, 66, 2), cols[i], i);
          for (var k = 0; k < 3; k++) {
            line(x - 4, 34.0 + k * 10, x + 4, 30.0 + k * 10, k + i, 1, Palette.white);
          }
          shape(Sketch.oval(x, 18, 3.5, 6), Palette.orange, i + 5, false);
        }
        Sketch.label(c, 'PARTY', const Offset(50, 80), size: 11);
      case ArtShape.banner:
        final rope = Path()
          ..moveTo(8, 26)
          ..quadraticBezierTo(50, 44, 92, 26);
        Sketch.stroke(c, rope, seed: seed, width: 1.6);
        final cols = [p, q, a, p];
        for (var i = 0; i < 4; i++) {
          final x = 20.0 + i * 20;
          final y = 30.0 + (i == 1 || i == 2 ? 5 : 1);
          shape(Sketch.poly([Offset(x - 9, y), Offset(x + 9, y), Offset(x, y + 26)]), cols[i], i);
        }
        shape(Sketch.rrect(22, 70, 78, 94, 4), Palette.white, 6, false);
        Sketch.label(c, 'YAY!', const Offset(50, 82), size: 12);
      case ArtShape.icecream:
        final body = Sketch.poly(const [Offset(22, 44), Offset(78, 44), Offset(72, 92), Offset(28, 92)]);
        shape(body, q);
        shape(Sketch.circle(38, 38, 13), p, 2);
        shape(Sketch.circle(60, 36, 13), Palette.cheese, 3);
        shape(Sketch.circle(49, 26, 12), Palette.chocolate, 4);
        Sketch.label(c, 'ICE CREAM', const Offset(50, 70), size: 9);
      case ArtShape.pizza:
        shape(Sketch.rrect(10, 40, 90, 92, 4), Palette.white);
        shape(Sketch.circle(50, 66, 22), Palette.brownBread, 2);
        shape(Sketch.circle(50, 66, 18), q, 3, false);
        shape(Sketch.circle(50, 66, 15), p, 4, false);
        for (final pt in const [[44, 60], [56, 62], [48, 74], [58, 72]]) {
          shape(Sketch.circle(pt[0] + 0.0, pt[1] + 0.0, 3), Palette.tomato, pt[0], false);
        }
        Sketch.label(c, 'PIZZA', const Offset(50, 30), size: 12);
        c.drawCircle(const Offset(20, 24), 2, Paint()..color = Palette.sky);
        c.drawCircle(const Offset(80, 22), 2, Paint()..color = Palette.sky);
      case ArtShape.frozenBag:
        final body = Path()
          ..moveTo(24, 22)
          ..lineTo(76, 22)
          ..cubicTo(84, 50, 84, 72, 76, 94)
          ..lineTo(24, 94)
          ..cubicTo(16, 72, 16, 50, 24, 22)
          ..close();
        shape(body, p);
        for (var i = 0; i < 5; i++) {
          shape(Sketch.circle(32.0 + i * 9, 76, 4.5), q, i, false);
        }
        shape(Sketch.rrect(30, 36, 70, 56, 4), Palette.white, 6, false);
        if (s.label != null) label(s.label!, 50, 46, 10);
        // snowflake
        for (var k = 0; k < 3; k++) {
          final ang = k * math.pi / 3;
          line(70 - math.cos(ang) * 6, 28 - math.sin(ang) * 6, 70 + math.cos(ang) * 6,
              28 + math.sin(ang) * 6, k, 1.2, Palette.white);
        }
    }
  }

  void _sprinkles(double cx, double cy, double r) {
    final rnd = SketchRandom(seed + 77);
    const cols = [Palette.tomato, Palette.sky, Palette.cheese, Palette.green, Palette.white];
    for (var i = 0; i < 14; i++) {
      final ang = rnd.next() * math.pi * 2, d = rnd.next() * r;
      final o = Offset(cx + math.cos(ang) * d, cy + math.sin(ang) * d * .6);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(rnd.next() * math.pi);
      c.drawRRect(RRect.fromLTRBR(-2.2, -.8, 2.2, .8, const Radius.circular(.8)),
          Paint()..color = cols[i % cols.length]);
      c.restore();
    }
  }

  void _eyes(double x1, double y1, double x2, double y2, double r) {
    final pnt = Paint()..color = Palette.graphite;
    c.drawCircle(Offset(x1, y1), r, pnt);
    c.drawCircle(Offset(x2, y2), r, pnt);
    final hl = Paint()..color = Colors.white;
    c.drawCircle(Offset(x1 + r * .35, y1 - r * .35), r * .35, hl);
    c.drawCircle(Offset(x2 + r * .35, y2 - r * .35), r * .35, hl);
  }

  void _smile(double x, double y, double r) {
    final path = Path()
      ..moveTo(x - r, y)
      ..quadraticBezierTo(x, y + r, x + r, y);
    Sketch.stroke(c, path, seed: seed, width: 1.4);
  }

  void _cheeks(double x1, double y1, double x2, double y2) {
    final pnt = Paint()
      ..color = Palette.pink.withValues(alpha: .7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    c.drawCircle(Offset(x1, y1), 3, pnt);
    c.drawCircle(Offset(x2, y2), 3, pnt);
  }

}
