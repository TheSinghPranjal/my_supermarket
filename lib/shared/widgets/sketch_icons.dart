import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';

/// Hand-drawn UI icons (no corporate icon fonts).
enum SketchIconType {
  home, back, play, gear, map, star, trolley, check, help, music, speaker, mute,
  close, plus, minus, store, album, truck, scan, bag, scale, coin, hand, arrowRight,
  lock, refresh, voice, vibrate, broom, gift, sparkle, flower, slice,
}

class SketchIcon extends StatelessWidget {
  const SketchIcon(this.type, {super.key, this.size = 40, this.color = Palette.graphite});
  final SketchIconType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      SketchArt(_IconPainter(type, color), width: size, height: size);
}

class _IconPainter extends CachedArtPainter {
  const _IconPainter(this.type, this.color);
  final SketchIconType type;
  final Color color;

  @override
  String get cacheKey => 'icon:${type.name}:${color.toARGB32()}';

  void _s(Canvas c, Path p, [double w = 7]) => Sketch.stroke(c, p, seed: type.index, width: w, color: color);
  void _f(Canvas c, Path p, Color fill) => Sketch.shape(c, p, fill, seed: type.index, width: 5, highlight: false);

  @override
  void paintArt(Canvas c) {
    switch (type) {
      case SketchIconType.home:
        _f(c, Sketch.poly(const [Offset(50, 12), Offset(90, 48), Offset(78, 48), Offset(78, 88), Offset(22, 88), Offset(22, 48), Offset(10, 48)]), Palette.cheese);
        _f(c, Sketch.rrect(42, 60, 58, 88, 4), Palette.tomato);
      case SketchIconType.back:
        _s(c, Path()..moveTo(60, 18)..lineTo(28, 50)..lineTo(60, 82), 12);
      case SketchIconType.arrowRight:
        _s(c, Path()..moveTo(40, 18)..lineTo(72, 50)..lineTo(40, 82), 12);
      case SketchIconType.play:
        _f(c, Sketch.poly(const [Offset(30, 14), Offset(84, 50), Offset(30, 86)]), Palette.green);
      case SketchIconType.gear:
        final p = Path();
        for (var i = 0; i < 16; i++) {
          final a = i * math.pi / 8;
          final r = i.isEven ? 42.0 : 32.0;
          final o = Offset(50 + math.cos(a) * r, 50 + math.sin(a) * r);
          i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        _f(c, p..close(), Palette.grey);
        _f(c, Sketch.circle(50, 50, 12), Palette.cream);
      case SketchIconType.map:
        _f(c, Sketch.poly(const [Offset(10, 22), Offset(36, 12), Offset(64, 22), Offset(90, 12), Offset(90, 80), Offset(64, 90), Offset(36, 80), Offset(10, 90)]), Palette.sun);
        _s(c, Path()..moveTo(36, 14)..lineTo(36, 80), 3);
        _s(c, Path()..moveTo(64, 22)..lineTo(64, 88), 3);
        _f(c, Sketch.circle(50, 46, 9), Palette.tomato);
      case SketchIconType.star:
        _f(c, Sketch.star(const Offset(50, 54), 42), Palette.cheese);
      case SketchIconType.trolley:
        _s(c, Path()..moveTo(6, 20)..lineTo(20, 22)..lineTo(30, 66)..lineTo(82, 66), 7);
        _f(c, Sketch.poly(const [Offset(22, 28), Offset(92, 28), Offset(84, 58), Offset(30, 58)]), Palette.sky);
        _f(c, Sketch.circle(36, 80, 8), Palette.graphite);
        _f(c, Sketch.circle(76, 80, 8), Palette.graphite);
      case SketchIconType.check:
        _s(c, Path()..moveTo(16, 52)..lineTo(40, 76)..lineTo(86, 22), 13);
      case SketchIconType.help:
        _f(c, Sketch.circle(50, 50, 42), Palette.sky);
        _s(c, Path()..moveTo(36, 36)..quadraticBezierTo(38, 20, 52, 20)..quadraticBezierTo(68, 22, 64, 38)..quadraticBezierTo(52, 48, 50, 60), 8);
        c.drawCircle(const Offset(50, 76), 6, Paint()..color = color);
      case SketchIconType.music:
        _s(c, Path()..moveTo(36, 74)..lineTo(36, 20)..lineTo(78, 12)..lineTo(78, 64), 7);
        _f(c, Sketch.oval(28, 76, 12, 9), Palette.purple);
        _f(c, Sketch.oval(70, 66, 12, 9), Palette.purple);
      case SketchIconType.speaker:
      case SketchIconType.mute:
        _f(c, Sketch.poly(const [Offset(12, 38), Offset(32, 38), Offset(56, 16), Offset(56, 84), Offset(32, 62), Offset(12, 62)]), Palette.cheese);
        if (type == SketchIconType.speaker) {
          _s(c, Path()..addArc(const Rect.fromLTRB(46, 30, 80, 70), -.9, 1.8), 5);
          _s(c, Path()..addArc(const Rect.fromLTRB(46, 16, 94, 84), -.9, 1.8), 5);
        } else {
          _s(c, Path()..moveTo(66, 36)..lineTo(90, 64), 7);
          _s(c, Path()..moveTo(90, 36)..lineTo(66, 64), 7);
        }
      case SketchIconType.voice:
        _f(c, Sketch.rrect(10, 14, 90, 70, 18), Palette.white);
        _f(c, Sketch.poly(const [Offset(26, 66), Offset(44, 66), Offset(22, 88)]), Palette.white);
        for (var i = 0; i < 3; i++) {
          c.drawCircle(Offset(32.0 + i * 18, 42), 5, Paint()..color = color);
        }
      case SketchIconType.vibrate:
        _f(c, Sketch.rrect(32, 12, 68, 88, 8), Palette.sky);
        for (final x in [18.0, 82.0]) {
          _s(c, Path()..moveTo(x, 30)..lineTo(x + (x < 50 ? -6 : 6), 42)..lineTo(x, 54)..lineTo(x + (x < 50 ? -6 : 6), 66), 4);
        }
      case SketchIconType.close:
        _s(c, Path()..moveTo(22, 22)..lineTo(78, 78), 12);
        _s(c, Path()..moveTo(78, 22)..lineTo(22, 78), 12);
      case SketchIconType.plus:
        _s(c, Path()..moveTo(50, 16)..lineTo(50, 84), 13);
        _s(c, Path()..moveTo(16, 50)..lineTo(84, 50), 13);
      case SketchIconType.minus:
        _s(c, Path()..moveTo(16, 50)..lineTo(84, 50), 13);
      case SketchIconType.store:
        _f(c, Sketch.rrect(14, 40, 86, 88, 4), Palette.beige);
        for (var i = 0; i < 4; i++) {
          _f(c, Sketch.rrect(10.0 + i * 20, 18, 30.0 + i * 20, 42, 3), i.isEven ? Palette.tomato : Palette.white);
        }
        _f(c, Sketch.rrect(40, 58, 60, 88, 3), Palette.sky);
      case SketchIconType.album:
        _f(c, Sketch.rrect(16, 10, 84, 90, 6), Palette.purple);
        _f(c, Sketch.star(const Offset(50, 46), 20), Palette.cheese);
        _f(c, Sketch.rrect(30, 70, 70, 80, 3), Palette.white);
      case SketchIconType.truck:
        _f(c, Sketch.rrect(34, 24, 94, 70, 4), Palette.cream);
        _f(c, Sketch.poly(const [Offset(6, 70), Offset(6, 46), Offset(16, 34), Offset(34, 34), Offset(34, 70)]), Palette.tomato);
        _f(c, Sketch.circle(22, 76, 9), Palette.graphite);
        _f(c, Sketch.circle(76, 76, 9), Palette.graphite);
      case SketchIconType.scan:
        _f(c, Sketch.rrect(12, 24, 88, 76, 10), Palette.graphite);
        c.drawLine(const Offset(18, 50), const Offset(82, 50), Paint()..color = Palette.tomato..strokeWidth = 6);
      case SketchIconType.bag:
        _s(c, Path()..moveTo(34, 34)..quadraticBezierTo(50, 6, 66, 34), 6);
        _f(c, Sketch.poly(const [Offset(16, 32), Offset(84, 32), Offset(90, 90), Offset(10, 90)]), Palette.green);
      case SketchIconType.scale:
        _f(c, Sketch.rrect(10, 30, 90, 40, 4), Palette.grey);
        _f(c, Sketch.rrect(20, 40, 80, 88, 8), Palette.white);
        _f(c, Sketch.rrect(30, 54, 70, 72, 4), Palette.mint);
      case SketchIconType.coin:
        _f(c, Sketch.circle(50, 50, 40), Palette.cheese);
        _f(c, Sketch.circle(50, 50, 26), Palette.sun);
      case SketchIconType.hand:
        _f(c, Sketch.rrect(38, 8, 56, 60, 9), Palette.white);
        _f(c, Sketch.rrect(26, 44, 80, 92, 16), Palette.white);
      case SketchIconType.lock:
        _s(c, Path()..addArc(const Rect.fromLTRB(28, 10, 72, 58), math.pi, math.pi), 8);
        _f(c, Sketch.rrect(18, 40, 82, 90, 10), Palette.cheese);
      case SketchIconType.refresh:
        _s(c, Path()..addArc(const Rect.fromLTRB(18, 18, 82, 82), -.3, 4.8), 9);
        _f(c, Sketch.poly(const [Offset(70, 8), Offset(92, 34), Offset(64, 36)]), color);
      case SketchIconType.broom:
        _s(c, Path()..moveTo(72, 8)..lineTo(44, 60), 7);
        _f(c, Sketch.poly(const [Offset(36, 52), Offset(58, 64), Offset(46, 94), Offset(10, 82)]), Palette.cheese);
      case SketchIconType.gift:
        _f(c, Sketch.rrect(16, 40, 84, 90, 4), Palette.pink);
        _f(c, Sketch.rrect(44, 40, 56, 90, 2), Palette.sky);
        _f(c, Sketch.oval(38, 30, 14, 9), Palette.sky);
        _f(c, Sketch.oval(62, 30, 14, 9), Palette.sky);
      case SketchIconType.sparkle:
        _f(c, Sketch.star(const Offset(50, 50), 44, .25), Palette.sun);
      case SketchIconType.flower:
        _s(c, Path()..moveTo(50, 50)..lineTo(50, 94), 5);
        for (var k = 0; k < 5; k++) {
          final a = -math.pi / 2 + k * math.pi * 2 / 5;
          _f(c, Sketch.circle(50 + math.cos(a) * 18, 36 + math.sin(a) * 18, 14), Palette.pink);
        }
        _f(c, Sketch.circle(50, 36, 10), Palette.sun);
      case SketchIconType.slice:
        _f(c, Sketch.poly(const [Offset(10, 80), Offset(90, 80), Offset(90, 40), Offset(10, 64)]), Palette.cheese);
        _f(c, Sketch.poly(const [Offset(10, 64), Offset(90, 40), Offset(90, 30), Offset(10, 56)]), Palette.pink);
    }
  }
}
