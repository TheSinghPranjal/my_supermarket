import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/audio/audio_manager.dart';

/// One shower of confetti: two poppers from the lower corners, then pieces
/// drifting down from the top. Plays once and never catches touches.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.delay = Duration.zero});
  final Duration delay;
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  static const _play = Duration(milliseconds: 6500);
  late final _c = AnimationController(vsync: this, duration: widget.delay + _play);
  final _pieces = _Piece.shower();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_c, _pieces, widget.delay.inMilliseconds / 1000)),
        ),
      );
}

class _Piece {
  _Piece(math.Random r, this.popper)
      : left = r.nextBool(),
        start = popper ? r.nextDouble() * .25 : .3 + r.nextDouble() * 2.6,
        x = r.nextDouble(),
        angle = (.27 + r.nextDouble() * .2) * math.pi,
        speed = 1.0 + r.nextDouble() * .75,
        fall = .2 + r.nextDouble() * .14,
        sway = .008 + r.nextDouble() * .02,
        phase = r.nextDouble() * math.pi * 2,
        spin = (r.nextDouble() - .5) * 9,
        flip = 3 + r.nextDouble() * 5,
        size = .011 + r.nextDouble() * .009,
        shape = r.nextInt(4),
        color = _colors[r.nextInt(_colors.length)];

  static const _colors = [
    Color(0xFFFF3D7F), Color(0xFFFFC21A), Color(0xFF35C94A), Color(0xFF2E9BFF), //
    Color(0xFF9B4DFF), Color(0xFFFF7A1A), Color(0xFF19D3C5),
  ];

  static List<_Piece> shower() {
    final r = math.Random();
    return [for (var i = 0; i < 90; i++) _Piece(r, true), for (var i = 0; i < 70; i++) _Piece(r, false)];
  }

  final bool popper, left;
  final double start, x, angle, speed, fall, sway, phase, spin, flip, size;
  final int shape;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.time, this.pieces, this.delay) : super(repaint: time);
  final AnimationController time;
  final List<_Piece> pieces;
  final double delay;

  @override
  void paint(Canvas canvas, Size size) {
    if (time.isCompleted) return;
    final now = time.value * time.duration!.inMilliseconds / 1000 - delay;
    final h = size.height, paint = Paint();
    for (final p in pieces) {
      final t = now - p.start;
      if (t < 0) continue;
      double x, y;
      if (p.popper) {
        // Shot upwards, slowed by the air, then floating down.
        final air = (1 - math.exp(-2.2 * t)) / 2.2;
        x = (p.left ? 0 : size.width) + (p.left ? 1 : -1) * math.cos(p.angle) * p.speed * 2.2 * h * air;
        y = h * .95 - math.sin(p.angle) * p.speed * 2.0 * h * air + h * .24 * t * t / (1 + t * .55);
      } else {
        x = p.x * size.width;
        y = h * (-.05 + p.fall * t * 1.4);
      }
      if (y > h * 1.05) continue;
      x += math.sin(t * 3 + p.phase) * p.sway * h * math.min(t, 1);
      final s = p.size * h;
      paint.color = p.color.withValues(alpha: ((6.2 - now) / .8).clamp(0.0, 1.0));
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.phase + p.spin * t)
        ..scale(1, math.cos(t * p.flip + p.phase).abs() * .85 + .15);
      switch (p.shape) {
        case 0:
          canvas.drawCircle(Offset.zero, s * .62, paint);
        case 1:
          canvas.drawPath(starPath(s), paint);
        default:
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 1.7, height: s), Radius.circular(s * .2)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// A five-pointed star around the origin.
Path starPath(double r) => Path()
  ..addPolygon([
    for (var i = 0; i < 10; i++) Offset.fromDirection(-math.pi / 2 + i * math.pi / 5, i.isEven ? r : r * .48),
  ], true);

/// Lands its children one after another: each spins in from above, bounces,
/// throws sparkles, and then keeps twinkling. Children that were not [earned]
/// simply appear. Lay out with [place], which positions a child by its index.
class StarShow extends StatefulWidget {
  const StarShow({super.key, required this.stars, required this.earned, required this.place, this.onLand});
  final List<Widget> stars;
  final int earned;
  final Widget Function(int index, Widget star) place;
  final void Function(int index, Sfx sound)? onLand;
  @override
  State<StarShow> createState() => _StarShowState();
}

class _StarShowState extends State<StarShow> with TickerProviderStateMixin {
  static const _ms = 2600, _first = 350, _gap = 520, _flight = 480;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _ms))..addListener(_landed);
  late final _twinkle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
  int _down = 0;

  void _landed() {
    while (_down < widget.earned && _down < widget.stars.length && _c.value * _ms >= _first + _down * _gap + _flight) {
      widget.onLand?.call(_down, _down + 1 == widget.earned ? Sfx.success : Sfx.sparkle);
      _down++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      _twinkle.stop();
    } else {
      if (!_c.isAnimating && !_c.isCompleted) _c.forward();
      if (!_twinkle.isAnimating) _twinkle.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _twinkle.dispose();
    super.dispose();
  }

  Widget _star(int i) {
    if (i >= widget.earned) return widget.stars[i];
    return AnimatedBuilder(
      animation: Listenable.merge([_c, _twinkle]),
      child: widget.stars[i],
      builder: (_, child) {
        final ms = _c.value * _ms - _first - i * _gap;
        if (ms <= 0) return const SizedBox.expand();
        final fly = Curves.easeIn.transform((ms / _flight).clamp(0.0, 1.0));
        final after = ((ms - _flight) / 700).clamp(0.0, 1.0);
        final bounce = after == 0 ? 0.0 : math.sin(after * math.pi * 3) * (1 - after) * .2;
        final glint = math.max(0.0, math.sin((_twinkle.value - i * .16) * math.pi * 2)) * (after == 1 ? 1 : 0);
        return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          if (after > 0 && after < 1) CustomPaint(painter: _Sparkles(after)),
          FractionalTranslation(
            translation: Offset((1 - i) * .9 * (1 - fly), -1.7 * (1 - fly)),
            child: Transform.rotate(
              angle: (1 - fly) * -math.pi * 1.6 + math.sin(_twinkle.value * math.pi * 2 + i) * .035 * (after == 1 ? 1 : 0),
              child: Transform.scale(
                scaleX: (.3 + .7 * fly) * (1 + bounce + glint * .06),
                scaleY: (.3 + .7 * fly) * (1 - bounce * .6 + glint * .06),
                child: child,
              ),
            ),
          ),
          if (glint > 0) CustomPaint(painter: _Glint(glint)),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        for (var i = 0; i < widget.stars.length; i++) widget.place(i, _star(i)),
      ]);
}

class _Sparkles extends CustomPainter {
  const _Sparkles(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide, out = Curves.easeOut.transform(t);
    canvas.drawCircle(
        c,
        r * (.4 + out * .55),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .09 * (1 - t)
          ..color = const Color(0xFFFFE45C).withValues(alpha: 1 - t));
    for (var i = 0; i < 10; i++) {
      final at = c + Offset.fromDirection(i * math.pi / 5 + .3, r * (.45 + out * (i.isEven ? .6 : .42)));
      canvas.drawPath(starPath(r * (i.isEven ? .1 : .07) * (1 - t * .7)).shift(at),
          Paint()..color = (i.isEven ? const Color(0xFFFFB300) : const Color(0xFFFF6FB5)).withValues(alpha: 1 - t * t));
    }
  }

  @override
  bool shouldRepaint(_Sparkles old) => old.t != t;
}

class _Glint extends CustomPainter {
  const _Glint(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * .17 * t, w = r * .16;
    final at = Offset(size.width * .7, size.height * .28);
    final p = Path()
      ..addPolygon([
        for (var i = 0; i < 8; i++) at + Offset.fromDirection(i * math.pi / 4, i.isEven ? r : w),
      ], true);
    canvas.drawPath(p, Paint()..color = Colors.white.withValues(alpha: t));
  }

  @override
  bool shouldRepaint(_Glint old) => old.t != t;
}
