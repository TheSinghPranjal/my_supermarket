import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../domain/entities/customer.dart';

/// Hand-drawn character model sheet: one character, one pose, one variant.
/// Motion (bobbing, swaying, hopping) is added by `CustomerAvatar`.
class CharacterPainter extends CachedArtPainter {
  const CharacterPainter(this.spec, this.pose, this.variant);
  final CharacterSpec spec;
  final CustomerPose pose;
  final AgeVariant variant;

  @override
  String get cacheKey => 'char:${spec.characterId}:${pose.name}:${variant.name}';

  @override
  Size get designSize => const Size(100, 140);

  @override
  void paintArt(Canvas c) => _CharacterDrawer(c, spec, pose, variant).draw();
}

class _CharacterDrawer {
  _CharacterDrawer(this.c, this.s, this.pose, this.variant)
      : seed = seedOf(s.characterId);
  final Canvas c;
  final CharacterSpec s;
  final CustomerPose pose;
  final AgeVariant variant;
  final int seed;
  static const w = 2.0;

  void shape(Path p, Color col, [int k = 0, bool hl = true]) =>
      Sketch.shape(c, p, col, seed: seed + k * 11, width: w, highlight: hl);

  bool get child => variant == AgeVariant.child;

  void draw() {
    Sketch.shadow(c, const Rect.fromLTRB(22, 128, 78, 138));
    if (child) {
      // Children are drawn smaller, standing on the same floor line.
      c.translate(50, 138);
      c.scale(.78);
      c.translate(-50, -138);
    }
    final headCy = child ? 44.0 : 42.0;
    final headR = child ? 27.0 : 25.0;

    _tail();
    if (s.species == Species.turtle) {
      shape(Sketch.oval(50, 96, 34, 30), s.accent ?? Palette.darkGreen, 30);
      for (var i = -1; i <= 1; i++) {
        shape(Sketch.circle(50 + i * 16.0, 92, 7), Palette.lighten(s.accent ?? Palette.darkGreen, .1), 31 + i, false);
      }
    }
    _legs();
    _body();
    _arms();
    if (s.species == Species.lion) {
      final mane = Path();
      for (var i = 0; i < 14; i++) {
        final ang = i * math.pi * 2 / 14;
        mane.addOval(Rect.fromCircle(
            center: Offset(50 + math.cos(ang) * (headR + 4), headCy + math.sin(ang) * (headR + 4)),
            radius: 10));
      }
      shape(mane, s.accent ?? Palette.orange, 40, false);
    }
    if (s.ear != EarType.floppy) _ears(headCy, headR);
    shape(Sketch.circle(50, headCy, headR), s.fur, 1);
    if (s.ear == EarType.floppy) _ears(headCy, headR);
    _face(headCy, headR);
    _accessory(headCy, headR);
    _held();
  }

  void _tail() {
    switch (s.species) {
      case Species.fox:
        final t = Path()
          ..moveTo(66, 112)
          ..cubicTo(96, 110, 98, 80, 88, 70)
          ..cubicTo(86, 90, 78, 100, 64, 102)
          ..close();
        shape(t, s.fur, 50);
        shape(Sketch.circle(88, 72, 5), Palette.white, 51, false);
      case Species.cat:
      case Species.mouse:
        final t = Path()
          ..moveTo(66, 118)
          ..cubicTo(90, 118, 92, 96, 84, 86);
        Sketch.stroke(c, t, seed: seed, width: s.species == Species.cat ? 5 : 2.5,
            color: Palette.darken(s.fur, .1));
      default:
        break;
    }
  }

  void _legs() {
    final shoe = Palette.darken(s.outfit, .25);
    final walking = pose == CustomerPose.walking || pose == CustomerPose.leaving;
    final lx = walking ? 36.0 : 40.0, rx = walking ? 64.0 : 60.0;
    shape(Sketch.rrect(lx - 6, 110, lx + 6, 132, 5), s.fur, 60, false);
    shape(Sketch.rrect(rx - 6, 110, rx + 6, 132, 5), s.fur, 61, false);
    shape(Sketch.oval(lx - 1, 132, 9, 5), shoe, 62, false);
    shape(Sketch.oval(rx + 1, 132, 9, 5), shoe, 63, false);
  }

  void _body() {
    final body = Path()
      ..moveTo(30, 118)
      ..cubicTo(24, 92, 30, 66, 50, 64)
      ..cubicTo(70, 66, 76, 92, 70, 118)
      ..close();
    shape(body, s.species == Species.penguin ? s.fur : s.outfit, 2);
    if (s.species == Species.penguin) {
      shape(Sketch.oval(50, 96, 14, 20), Palette.white, 3, false);
      // scarf as outfit
      shape(Sketch.rrect(34, 64, 66, 72, 4), s.outfit, 4, false);
    } else {
      // pocket / apron detail
      shape(Sketch.rrect(40, 92, 60, 108, 4), Palette.lighten(s.outfit, .12), 3, false);
      if (s.species == Species.hamster) {
        Sketch.label(c, 'PIP', const Offset(50, 100), size: 9);
      }
      for (var i = 0; i < 2; i++) {
        c.drawCircle(Offset(50, 76.0 + i * 8), 1.6, Paint()..color = Palette.graphite);
      }
    }
  }

  void _arm(double sx, double sy, double ex, double ey, int k) {
    final p = Path()
      ..moveTo(sx, sy)
      ..quadraticBezierTo((sx + ex) / 2 + (ex > sx ? -2 : 2), (sy + ey) / 2 + 4, ex, ey);
    c.drawPath(
        Sketch.wobble(p, seed: seed + k, amp: 1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..color = s.species == Species.penguin ? s.fur : s.outfit);
    Sketch.stroke(c, p, seed: seed + k, width: 1.2);
    shape(Sketch.circle(ex, ey, 6), s.fur, 70 + k, false);
  }

  void _arms() {
    switch (pose) {
      case CustomerPose.happy:
        _arm(32, 76, 16, 50, 1);
        _arm(68, 76, 84, 50, 2);
      case CustomerPose.surprised:
        _arm(32, 76, 22, 58, 1);
        _arm(68, 76, 78, 58, 2);
      case CustomerPose.thankful:
        _arm(32, 76, 44, 92, 1);
        _arm(68, 76, 56, 92, 2);
      case CustomerPose.leaving:
        _arm(32, 76, 26, 104, 1);
        _arm(68, 76, 86, 54, 2);
      case CustomerPose.pushingTrolley:
        _arm(32, 76, 18, 92, 1);
        _arm(68, 76, 86, 92, 2);
      case CustomerPose.walking:
        _arm(32, 76, 22, 100, 1);
        _arm(68, 76, 80, 98, 2);
      case CustomerPose.shopping:
      case CustomerPose.carryingBasket:
        _arm(32, 76, 26, 104, 1);
        _arm(68, 76, 80, 90, 2);
      case CustomerPose.waiting:
      case CustomerPose.idle:
        _arm(32, 76, 28, 106, 1);
        _arm(68, 76, 72, 106, 2);
    }
  }

  void _ears(double cy, double r) {
    final inner = s.earInner ?? Palette.lighten(s.fur, .1);
    switch (s.ear) {
      case EarType.round:
        final col = s.accent ?? Palette.graphite;
        shape(Sketch.circle(50 - r * .8, cy - r * .8, 9), col, 80);
        shape(Sketch.circle(50 + r * .8, cy - r * .8, 9), col, 81);
      case EarType.small:
        shape(Sketch.circle(50 - r * .78, cy - r * .78, 8), s.fur, 80);
        shape(Sketch.circle(50 + r * .78, cy - r * .78, 8), s.fur, 81);
        shape(Sketch.circle(50 - r * .78, cy - r * .78, 4), inner, 82, false);
        shape(Sketch.circle(50 + r * .78, cy - r * .78, 4), inner, 83, false);
      case EarType.bigRound:
        shape(Sketch.circle(50 - r * .9, cy - r * .7, 14), s.fur, 80);
        shape(Sketch.circle(50 + r * .9, cy - r * .7, 14), s.fur, 81);
        shape(Sketch.circle(50 - r * .9, cy - r * .7, 8), inner, 82, false);
        shape(Sketch.circle(50 + r * .9, cy - r * .7, 8), inner, 83, false);
      case EarType.long:
        for (final side in const [-1.0, 1.0]) {
          final x = 50 + side * 11;
          final droop = child && side > 0;
          c.save();
          c.translate(x, cy - r * .7);
          c.rotate(side * .15 + (droop ? .9 : 0));
          shape(Sketch.oval(0, -20, 8, 22), s.fur, 80 + side.toInt());
          shape(Sketch.oval(0, -20, 4, 15), inner, 82 + side.toInt(), false);
          c.restore();
        }
      case EarType.pointy:
        for (final side in const [-1.0, 1.0]) {
          final bx = 50 + side * r * .75;
          final ear = Sketch.poly([
            Offset(bx - 10, cy - r * .45),
            Offset(bx + side * 4, cy - r - 14),
            Offset(bx + 10, cy - r * .45),
          ]);
          shape(ear, s.fur, 80 + side.toInt());
          final innerEar = Sketch.poly([
            Offset(bx - 5, cy - r * .55),
            Offset(bx + side * 3, cy - r - 6),
            Offset(bx + 5, cy - r * .55),
          ]);
          shape(innerEar, inner, 82 + side.toInt(), false);
        }
      case EarType.floppy:
        final col = s.accent ?? Palette.darken(s.fur, .15);
        for (final side in const [-1.0, 1.0]) {
          final x = 50 + side * (r - 1);
          c.save();
          c.translate(x, cy - r * .75);
          c.rotate(side * .25);
          shape(Sketch.oval(0, 16, 9, 20), col, 80 + side.toInt());
          c.restore();
        }
      case EarType.none:
        break;
    }
  }

  void _face(double cy, double r) {
    // Muzzle / face patch
    if (s.species == Species.penguin) {
      shape(Sketch.oval(50, cy + 4, r * .75, r * .7), Palette.white, 90, false);
    } else if (s.species != Species.panda && s.species != Species.turtle) {
      shape(Sketch.oval(50, cy + r * .35, r * .5, r * .36), s.face, 90, false);
    }
    if (s.species == Species.panda) {
      for (final side in const [-1.0, 1.0]) {
        c.save();
        c.translate(50 + side * 10, cy - 1);
        c.rotate(side * -.5);
        shape(Sketch.oval(0, 0, 6.5, 8.5), Palette.graphite, 91, false);
        c.restore();
      }
    }
    final eyeY = cy - 2;
    final eye = Paint()..color = s.species == Species.panda ? Colors.white : Palette.graphite;
    final happyEyes = pose == CustomerPose.happy || pose == CustomerPose.thankful;
    if (happyEyes) {
      for (final side in const [-1.0, 1.0]) {
        final p = Path()
          ..moveTo(50 + side * 10 - 4, eyeY + 1)
          ..quadraticBezierTo(50 + side * 10, eyeY - 4, 50 + side * 10 + 4, eyeY + 1);
        Sketch.stroke(c, p, seed: seed, width: 2,
            color: s.species == Species.panda ? Colors.white : Palette.graphite);
      }
    } else {
      final er = pose == CustomerPose.surprised ? 3.6 : 2.8;
      for (final side in const [-1.0, 1.0]) {
        c.drawCircle(Offset(50 + side * 10, eyeY), er, eye);
        if (s.species != Species.panda) {
          c.drawCircle(Offset(50 + side * 10 + 1, eyeY - 1), er * .38, Paint()..color = Colors.white);
        } else {
          c.drawCircle(Offset(50 + side * 10, eyeY), er * .5, Paint()..color = Palette.graphite);
        }
      }
    }
    if (s.species == Species.lion || s.species == Species.cat || s.species == Species.fox || s.species == Species.mouse) {
      // whiskers
      for (final side in const [-1.0, 1.0]) {
        for (var k = 0; k < 2; k++) {
          Sketch.line(c, Offset(50 + side * 9, cy + 8 + k * 3.0),
              Offset(50 + side * 21, cy + 6 + k * 5.0),
              seed: seed + k, width: .8);
        }
      }
    }
    // Nose / beak
    if (s.species == Species.penguin) {
      shape(Sketch.poly([Offset(44, cy + 6), Offset(56, cy + 6), Offset(50, cy + 13)]),
          s.accent ?? Palette.orange, 92, false);
    } else {
      c.drawOval(Rect.fromCenter(center: Offset(50, cy + 6), width: 7, height: 5),
          Paint()..color = s.species == Species.bunny || s.species == Species.mouse ? Palette.berry : Palette.graphite);
    }
    // Mouth
    final my = cy + 12;
    if (pose == CustomerPose.surprised) {
      shape(Sketch.oval(50, my + 2, 3.5, 4.5), Palette.berry, 93, false);
    } else if (pose == CustomerPose.happy) {
      final m = Path()
        ..moveTo(43, my - 1)
        ..quadraticBezierTo(50, my + 10, 57, my - 1)
        ..close();
      shape(m, Palette.berry, 94, false);
    } else if (pose == CustomerPose.waiting) {
      Sketch.line(c, Offset(46, my + 1), Offset(54, my + 1), seed: seed, width: 1.4);
    } else {
      final m = Path()
        ..moveTo(44, my)
        ..quadraticBezierTo(47, my + 4, 50, my)
        ..quadraticBezierTo(53, my + 4, 56, my);
      Sketch.stroke(c, m, seed: seed, width: 1.4);
    }
    // Cheeks
    final cheek = Paint()
      ..color = Palette.pink.withValues(alpha: .65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    c.drawCircle(Offset(50 - r * .62, cy + 7), 4.5, cheek);
    c.drawCircle(Offset(50 + r * .62, cy + 7), 4.5, cheek);
    if (pose == CustomerPose.surprised) {
      for (final side in const [-1.0, 1.0]) {
        Sketch.line(c, Offset(50 + side * 6, eyeY - 9), Offset(50 + side * 14, eyeY - 10),
            seed: seed + 3, width: 1.4);
      }
    }
  }

  void _accessory(double cy, double r) {
    switch (variant) {
      case AgeVariant.elder:
        for (final side in const [-1.0, 1.0]) {
          final g = Path()..addOval(Rect.fromCircle(center: Offset(50 + side * 10, cy - 2), radius: 6));
          Sketch.outline(c, g, seed: seed + 5, width: 1.4);
        }
        Sketch.line(c, Offset(46, cy - 2), Offset(54, cy - 2), seed: seed, width: 1.2);
      case AgeVariant.child:
        if (s.ear == EarType.long || s.species == Species.cat || s.species == Species.mouse) {
          // bow
          final bx = 50 + r * .55, by = cy - r * .8;
          shape(Sketch.poly([Offset(bx, by), Offset(bx - 9, by - 6), Offset(bx - 9, by + 6)]), Palette.tomato, 100, false);
          shape(Sketch.poly([Offset(bx, by), Offset(bx + 9, by - 6), Offset(bx + 9, by + 6)]), Palette.tomato, 101, false);
          shape(Sketch.circle(bx, by, 3), Palette.berry, 102, false);
        } else {
          // cap
          final cap = Path()
            ..moveTo(50 - r * .85, cy - r * .35)
            ..cubicTo(50 - r * .9, cy - r * 1.25, 50 + r * .9, cy - r * 1.25, 50 + r * .85, cy - r * .35)
            ..close();
          shape(cap, Palette.sky, 100);
          shape(Sketch.rrect(50, cy - r * .45, 50 + r * 1.2, cy - r * .25, 3), Palette.deepBlue, 101, false);
        }
      case AgeVariant.adult:
        if (s.species == Species.hamster) {
          // cashier visor
          shape(Sketch.rrect(50 - r * .8, cy - r * .85, 50 + r * .8, cy - r * .62, 3), Palette.tomato, 100, false);
        }
    }
  }

  void _held() {
    switch (pose) {
      case CustomerPose.shopping:
        // a little picture shopping list
        c.save();
        c.translate(82, 84);
        c.rotate(.15);
        shape(Sketch.rrect(-10, -14, 10, 14, 2), Palette.white, 110, false);
        for (var i = 0; i < 3; i++) {
          c.drawCircle(Offset(-5, -8.0 + i * 8), 2, Paint()..color = [Palette.tomato, Palette.cheese, Palette.sky][i]);
          Sketch.line(c, Offset(-1, -8.0 + i * 8), Offset(7, -8.0 + i * 8), seed: i, width: 1);
        }
        c.restore();
      case CustomerPose.carryingBasket:
        final handle = Path()
          ..moveTo(70, 96)
          ..quadraticBezierTo(82, 76, 94, 96);
        Sketch.stroke(c, handle, seed: seed, width: 2.4, color: Palette.tomato);
        shape(Sketch.poly(const [Offset(66, 96), Offset(98, 96), Offset(94, 114), Offset(70, 114)]), Palette.tomato, 111);
      case CustomerPose.thankful:
        final heart = Path()
          ..moveTo(50, 98)
          ..cubicTo(36, 88, 42, 76, 50, 84)
          ..cubicTo(58, 76, 64, 88, 50, 98)
          ..close();
        shape(heart, Palette.tomato, 112);
      default:
        break;
    }
  }
}
