import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'palette.dart';

/// Deterministic pseudo random generator so every asset is drawn the same way
/// on every frame and on every device.
class SketchRandom {
  SketchRandom(int seed) : _s = (seed & 0x7fffffff) | 1;
  int _s;

  double next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s / 0x7fffffff;
  }

  double range(double a, double b) => a + (b - a) * next();
}

int seedOf(String s) =>
    s.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);

/// Hand-drawn watercolour + pencil primitives shared by every painter.
abstract final class Sketch {
  /// Resamples [path] and jitters it along its normal → imperfect pencil line.
  static Path wobble(Path path,
      {required int seed, double amp = 1.0, double step = 4}) {
    final out = Path();
    final r = SketchRandom(seed);
    for (final m in path.computeMetrics()) {
      final len = m.length;
      if (len < 0.5) continue;
      final n = math.max(3, (len / step).ceil());
      final phase = r.next() * 100;
      final f1 = 0.05 + r.next() * 0.05;
      for (var i = 0; i <= n; i++) {
        final t = len * i / n;
        final tan = m.getTangentForOffset(math.min(t, len - 0.001));
        if (tan == null) continue;
        final normal = Offset(-tan.vector.dy, tan.vector.dx);
        var d = amp *
            (math.sin(t * f1 + phase) * 0.6 +
                math.sin(t * 0.021 + phase * 1.7) * 0.4);
        // Ends of open strokes taper back on to the true path.
        if (!m.isClosed) {
          final edge = math.min(i, n - i) / 3;
          d *= edge.clamp(0.0, 1.0);
        }
        final p = tan.position + normal * d;
        if (i == 0) {
          out.moveTo(p.dx, p.dy);
        } else {
          out.lineTo(p.dx, p.dy);
        }
      }
      if (m.isClosed) out.close();
    }
    return out;
  }

  /// Layered translucent washes with a pigment-pooled rim and soft highlight.
  static void watercolor(Canvas c, Path path, Color color,
      {int seed = 1, bool highlight = true, bool rim = true}) {
    final b = path.getBounds();
    if (b.isEmpty) return;
    final r = SketchRandom(seed);
    final s = b.shortestSide;
    for (var k = 0; k < 3; k++) {
      c.save();
      c.translate(r.range(-1, 1) * s * .015, r.range(-1, 1) * s * .015);
      c.drawPath(
          path, Paint()..color = color.withValues(alpha: k == 0 ? .75 : .45));
      c.restore();
    }
    c.save();
    c.clipPath(path);
    if (rim) {
      final w = math.max(1.5, s * .12);
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..color = Palette.darken(color, .18).withValues(alpha: .35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .45));
    }
    if (highlight && s > 6) {
      final hl = Rect.fromCenter(
          center: Offset(b.left + b.width * .34, b.top + b.height * .3),
          width: b.width * .38,
          height: b.height * .26);
      c.drawOval(
          hl,
          Paint()
            ..color = Colors.white.withValues(alpha: .38)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .06));
    }
    // Granulation speckles.
    final speck = Paint()..color = Palette.darken(color, .25).withValues(alpha: .18);
    final count = (b.width * b.height / 140).clamp(3, 40).toInt();
    for (var i = 0; i < count; i++) {
      c.drawCircle(
          Offset(b.left + r.next() * b.width, b.top + r.next() * b.height),
          math.max(.4, s * .012),
          speck);
    }
    c.restore();
  }

  /// Double pencil stroke: a firm line and a lighter offset line.
  static void outline(Canvas c, Path path,
      {int seed = 3, double width = 2, Color color = Palette.graphite}) {
    final firm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: .85);
    c.drawPath(wobble(path, seed: seed, amp: width * .45), firm);
    c.drawPath(
        wobble(path, seed: seed + 7, amp: width * .8),
        firm
          ..strokeWidth = width * .55
          ..color = color.withValues(alpha: .3));
  }

  /// Watercolour fill + pencil outline in one call.
  static void shape(Canvas c, Path path, Color fill,
      {int seed = 1, double width = 2, bool highlight = true}) {
    watercolor(c, path, fill, seed: seed, highlight: highlight);
    outline(c, path, seed: seed + 1, width: width);
  }

  /// A single wobbly pencil line.
  static void line(Canvas c, Offset a, Offset b,
      {int seed = 5, double width = 2, Color color = Palette.graphite}) {
    final p = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    c.drawPath(
        wobble(p, seed: seed, amp: width * .5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: .85));
  }

  /// Wobbly open stroke along an arbitrary path (no fill).
  static void stroke(Canvas c, Path p,
      {int seed = 5, double width = 2, Color color = Palette.graphite}) {
    c.drawPath(
        wobble(p, seed: seed, amp: width * .5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: .85));
  }

  /// Colour-pencil hatching clipped to [clip].
  static void hatch(Canvas c, Path clip, Color color,
      {double spacing = 6, double width = 1, int seed = 9, double alpha = .35}) {
    final b = clip.getBounds();
    final r = SketchRandom(seed);
    c.save();
    c.clipPath(clip);
    final p = Paint()
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: alpha);
    for (var x = b.left - b.height; x < b.right; x += spacing) {
      final j = r.range(-1, 1) * spacing * .25;
      c.drawLine(Offset(x + j, b.bottom), Offset(x + b.height + j, b.top), p);
    }
    c.restore();
  }

  /// Soft contact shadow.
  static void shadow(Canvas c, Rect oval, {double alpha = .22}) {
    c.drawOval(
        oval,
        Paint()
          ..color = Palette.graphite.withValues(alpha: alpha)
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, oval.height * .35 + 1));
  }

  /// Small hand-lettered text painted onto artwork.
  static void label(Canvas c, String text, Offset center,
      {double size = 10, Color color = Palette.graphite, double maxWidth = 80}) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(
              fontFamily: 'PatrickHand',
              fontSize: size,
              color: color,
              height: 1)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
    )..layout(maxWidth: maxWidth);
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  static Path rrect(double l, double t, double r, double b, double rad) =>
      Path()
        ..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(rad)));

  static Path oval(double cx, double cy, double rx, double ry) => Path()
    ..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

  static Path circle(double cx, double cy, double r) => oval(cx, cy, r, r);

  static Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

  /// Five-point star path.
  static Path star(Offset c, double outer, [double innerRatio = .5]) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? outer : outer * innerRatio;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = c + Offset(math.cos(a) * rad, math.sin(a) * rad);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }
}

/// LRU cache of recorded pictures keyed by asset id and size, so a product
/// drawn on 30 shelves is only rasterised once per size.
class SketchPictureCache {
  SketchPictureCache._();
  static final instance = SketchPictureCache._();
  static const _max = 400;
  final _map = <String, ui.Picture>{};

  ui.Picture obtain(String key, Size size, void Function(Canvas, Size) draw) {
    final k = '$key@${size.width.round()}x${size.height.round()}';
    final hit = _map.remove(k);
    if (hit != null) {
      _map[k] = hit;
      return hit;
    }
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    draw(canvas, size);
    final pic = rec.endRecording();
    _map[k] = pic;
    if (_map.length > _max) {
      final old = _map.keys.first;
      _map.remove(old)?.dispose();
    }
    return pic;
  }

  void clear() {
    for (final p in _map.values) {
      p.dispose();
    }
    _map.clear();
  }
}

/// Base painter that draws artwork in a normalised [designSize] box, scaled
/// to fit, and caches the result.
abstract class CachedArtPainter extends CustomPainter {
  const CachedArtPainter();

  String get cacheKey;
  Size get designSize => const Size(100, 100);

  void paintArt(Canvas canvas);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final pic = SketchPictureCache.instance.obtain(cacheKey, size, (c, s) {
      final scale = math.min(s.width / designSize.width, s.height / designSize.height);
      c.translate((s.width - designSize.width * scale) / 2,
          (s.height - designSize.height * scale) / 2);
      c.scale(scale);
      paintArt(c);
    });
    canvas.drawPicture(pic);
  }

  @override
  bool shouldRepaint(covariant CachedArtPainter oldDelegate) =>
      oldDelegate.cacheKey != cacheKey;
}

/// Convenience widget for a cached art painter.
class SketchArt extends StatelessWidget {
  const SketchArt(this.painter, {super.key, this.width, this.height});
  final CachedArtPainter painter;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(painter: painter),
        ),
      );
}

/// Base painter for scene art drawn at its real size (backgrounds, shelf
/// units). Cached per key and size.
abstract class SizedArtPainter extends CustomPainter {
  const SizedArtPainter();

  String get cacheKey;

  void paintSized(Canvas canvas, Size size);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawPicture(
        SketchPictureCache.instance.obtain(cacheKey, size, paintSized));
  }

  @override
  bool shouldRepaint(covariant SizedArtPainter oldDelegate) =>
      oldDelegate.cacheKey != cacheKey;
}

/// Warm paper with grain speckles and fibres, drawn at any size.
class PaperPainter extends SizedArtPainter {
  const PaperPainter({this.tint = Palette.cream, this.key = 'paper'});
  final Color tint;
  final String key;

  @override
  String get cacheKey => '$key:${tint.toARGB32()}';

  @override
  void paintSized(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = tint);
    final r = SketchRandom(42);
    final speck = Paint()..color = Palette.beige.withValues(alpha: .55);
    final n = (s.width * s.height / 900).clamp(50, 2500).toInt();
    for (var i = 0; i < n; i++) {
      c.drawCircle(Offset(r.next() * s.width, r.next() * s.height),
          r.range(.4, 1.3), speck);
    }
    final fibre = Paint()
      ..strokeWidth = .6
      ..color = Palette.wood.withValues(alpha: .08);
    for (var i = 0; i < n ~/ 6; i++) {
      final o = Offset(r.next() * s.width, r.next() * s.height);
      final a = r.next() * math.pi;
      c.drawLine(o, o + Offset(math.cos(a), math.sin(a)) * r.range(4, 14), fibre);
    }
    // soft vignette
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, Palette.wood.withValues(alpha: .12)],
            stops: const [.65, 1],
          ).createShader(Offset.zero & s));
  }
}
