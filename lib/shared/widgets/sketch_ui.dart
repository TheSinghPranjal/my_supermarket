import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/audio/audio_manager.dart';
import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';
import '../art/deco_art.dart';
import 'sketch_icons.dart';

/// Wobbly bordered paper panel.
class SketchPanel extends StatelessWidget {
  const SketchPanel({
    super.key,
    required this.child,
    this.color = Palette.cream,
    this.padding,
    this.seed = 1,
    this.borderWidth = 2.4,
    this.radius = 22,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry? padding;
  final int seed;
  final double borderWidth;
  final double radius;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PanelPainter(color, seed, borderWidth, radius * context.u * 1.6),
        child: Padding(padding: padding ?? EdgeInsets.all(18 * context.u), child: child),
      );
}

class _PanelPainter extends CustomPainter {
  _PanelPainter(this.color, this.seed, this.width, this.radius);
  final Color color;
  final int seed;
  final double width;
  final double radius;

  @override
  void paint(Canvas c, Size s) {
    final r = math.min(radius, s.shortestSide / 2);
    final path = Sketch.rrect(0, 0, s.width, s.height, r);
    c.drawRRect(RRect.fromLTRBR(3, 5, s.width + 3, s.height + 5, Radius.circular(r)),
        Paint()..color = Palette.paperShadow..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    Sketch.watercolor(c, path, color, seed: seed, highlight: false);
    Sketch.outline(c, path, seed: seed + 3, width: width);
  }

  @override
  bool shouldRepaint(_PanelPainter old) =>
      old.color != color || old.seed != seed || old.width != width || old.radius != radius;
}

/// Big, bouncy, hand-drawn button. Always ≥ 64 logical px for small hands.
class SketchButton extends ConsumerStatefulWidget {
  const SketchButton({
    super.key,
    this.label,
    this.icon,
    required this.onTap,
    this.color = Palette.cheese,
    this.size = 1,
    this.enabled = true,
    this.sound = Sfx.pop,
    this.semantic,
    this.width,
  });

  final String? label;
  final SketchIconType? icon;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final bool enabled;
  final Sfx sound;
  final String? semantic;
  final double? width;

  @override
  ConsumerState<SketchButton> createState() => _SketchButtonState();
}

class _SketchButtonState extends ConsumerState<SketchButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final h = math.max(64.0, 110 * u * widget.size);
    final on = widget.enabled && widget.onTap != null;
    final col = on ? widget.color : Palette.beige;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.icon != null) SketchIcon(widget.icon!, size: h * .5),
        if (widget.icon != null && widget.label != null) SizedBox(width: 10 * u),
        if (widget.label != null)
          Flexible(
            child: Text(widget.label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: kFont, fontSize: h * .36, color: on ? Palette.graphite : Palette.grey)),
          ),
      ],
    );
    return Semantics(
      button: true,
      enabled: on,
      label: widget.semantic ?? widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: on
            ? (_) {
                setState(() => _down = false);
                final a = ref.read(audioProvider);
                a.play(widget.sound);
                a.tap();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? .92 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            width: widget.width,
            constraints: BoxConstraints(minHeight: h, minWidth: h),
            child: CustomPaint(
              painter: _PanelPainter(col, (widget.label ?? widget.icon?.name ?? 'b').hashCode & 0xffff, 2.6, h / 2.4),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: widget.label == null ? 0 : h * .32, vertical: h * .08),
                child: Center(widthFactor: 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon-only button (home, back, help…).
class RoundSketchButton extends StatelessWidget {
  const RoundSketchButton(this.icon, {super.key, required this.onTap, this.color = Palette.cream, this.size = 1, this.semantic});
  final SketchIconType icon;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final String? semantic;
  @override
  Widget build(BuildContext context) =>
      SketchButton(icon: icon, onTap: onTap, color: color, size: size, semantic: semantic ?? icon.name);
}

/// Coins + stars counter chips.
class WalletChips extends StatelessWidget {
  const WalletChips({super.key, required this.coins, required this.stars});
  final int coins;
  final int stars;
  @override
  Widget build(BuildContext context) {
    final u = context.u;
    Widget chip(Widget icon, int v) => SketchPanel(
          padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 8 * u),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 50 * u, height: 50 * u, child: icon),
            SizedBox(width: 8 * u),
            Text('$v', style: context.ts(40)),
          ]),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      chip(const CustomPaint(painter: CoinIconPainter()), coins),
      SizedBox(width: 12 * u),
      chip(const CustomPaint(painter: StarIconPainter()), stars),
    ]);
  }
}

/// Speech bubble with a tail pointing left/down to the speaker.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.child, this.tailLeft = true, this.color = Palette.white});
  final Widget child;
  final bool tailLeft;
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BubblePainter(color, tailLeft),
        child: Padding(
          padding: EdgeInsets.fromLTRB(22 * context.u, 16 * context.u, 22 * context.u, 34 * context.u),
          child: child,
        ),
      );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color, this.tailLeft);
  final Color color;
  final bool tailLeft;
  @override
  void paint(Canvas c, Size s) {
    final h = s.height - 18;
    final body = Sketch.rrect(0, 0, s.width, h, math.min(28, h / 2));
    final tx = tailLeft ? s.width * .22 : s.width * .7;
    final tail = Sketch.poly([Offset(tx - 14, h - 2), Offset(tx + 14, h - 2), Offset(tx - 8, s.height)]);
    final all = Path.combine(PathOperation.union, body, tail);
    Sketch.watercolor(c, all, color, seed: 4, highlight: false);
    Sketch.outline(c, all, seed: 5, width: 2.2);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color || old.tailLeft != tailLeft;
}

/// Sketchy progress bar.
class SketchProgress extends StatelessWidget {
  const SketchProgress({super.key, required this.value, this.color = Palette.green, this.height = 28});
  final double value;
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height * context.u,
        child: CustomPaint(painter: _ProgressPainter(value.clamp(0, 1), color)),
      );
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.v, this.color);
  final double v;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final r = s.height / 2;
    final track = Sketch.rrect(0, 0, s.width, s.height, r);
    Sketch.watercolor(c, track, Palette.beige, seed: 1, highlight: false);
    if (v > 0) {
      Sketch.watercolor(c, Sketch.rrect(0, 0, math.max(s.height, s.width * v), s.height, r), color, seed: 2, highlight: false);
    }
    Sketch.outline(c, track, seed: 3, width: 2);
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.v != v || old.color != color;
}

/// Gentle hint bubble that floats in at the top and fades away.
class GentleHint {
  static OverlayEntry? _current;

  static void show(BuildContext context, String text, {Color color = Palette.white, WidgetRef? ref}) {
    _current?.remove();
    _current = null;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _HintToast(
        text: text,
        color: color,
        onDone: () {
          if (_current == entry) _current = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
    ref?.read(audioProvider).say(text);
  }
}

class _HintToast extends StatefulWidget {
  const _HintToast({required this.text, required this.color, required this.onDone});
  final String text;
  final Color color;
  final VoidCallback onDone;
  @override
  State<_HintToast> createState() => _HintToastState();
}

class _HintToastState extends State<_HintToast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    return Positioned(
      top: 120 * u,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) {
            final t = _c.value;
            final o = t < .1 ? t / .1 : (t > .85 ? (1 - t) / .15 : 1.0);
            return Opacity(
              opacity: o.clamp(0, 1),
              child: Transform.translate(offset: Offset(0, (1 - o) * -20), child: child),
            );
          },
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 1000 * u),
              child: SketchPanel(
                color: widget.color,
                padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 16 * u),
                child: Text(widget.text, textAlign: TextAlign.center, style: context.ts(46)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Little star/sparkle burst (≤12 particles) for positive feedback.
class SparkleBurst extends StatefulWidget {
  const SparkleBurst({super.key, this.size = 160, this.color = Palette.cheese});
  final double size;
  final Color color;
  @override
  State<SparkleBurst> createState() => _SparkleBurstState();
}

class _SparkleBurstState extends State<SparkleBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _BurstPainter(_c.value, widget.color),
          ),
        ),
      );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    if (t >= 1) return;
    final center = s.center(Offset.zero);
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5;
      final d = s.width * .45 * Curves.easeOut.transform(t);
      final p = center + Offset(math.cos(a), math.sin(a)) * d;
      final path = Sketch.star(p, s.width * .07 * (1 - t) + 1);
      c.drawPath(path, Paint()..color = (i.isEven ? color : Palette.tomato).withValues(alpha: 1 - t));
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// Gently wiggles its child when [trigger] changes (wrong-answer feedback).
class Wiggle extends StatefulWidget {
  const Wiggle({super.key, required this.trigger, required this.child});
  final int trigger;
  final Widget child;
  @override
  State<Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<Wiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(Wiggle old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => Transform.rotate(
          angle: math.sin(_c.value * math.pi * 6) * .12 * (1 - _c.value),
          child: child,
        ),
      );
}

/// Bounces once whenever [trigger] changes (e.g. the trolley receiving items).
class BounceOnChange extends StatefulWidget {
  const BounceOnChange({super.key, required this.trigger, required this.child, this.amount = .08});
  final Object trigger;
  final Widget child;
  final double amount;
  @override
  State<BounceOnChange> createState() => _BounceOnChangeState();
}

class _BounceOnChangeState extends State<BounceOnChange> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(BounceOnChange old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => Transform.scale(scale: 1 + math.sin(_c.value * math.pi) * widget.amount, child: child),
      );
}

/// Animated tutorial hand that taps toward a spot.
class TutorialHand extends StatefulWidget {
  const TutorialHand({super.key, this.size = 110, this.drag = Offset.zero});
  final double size;

  /// Where to carry something to; zero means "tap here".
  final Offset drag;
  @override
  State<TutorialHand> createState() => _TutorialHandState();
}

class _TutorialHandState extends State<TutorialHand> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: widget.drag == Offset.zero ? 1300 : 2300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.value = .3 : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: widget.size,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, hand) {
                final t = _c.value, size = widget.size;
                double part(double a, double b, [Curve curve = Curves.easeInOut]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
                // Reach in, press, (carry), let go, draw back.
                final drags = widget.drag != Offset.zero;
                final (press, release) = drags ? (.18, .74) : (.36, .56);
                final down = part(press - .1, press) * (1 - part(release, release + .1));
                final away = 1 - part(0, press - .06) + part(release + .08, 1);
                final carried = drags ? widget.drag * part(press + .04, release - .03) : Offset.zero;
                final fade = drags ? part(0, .08) * (1 - part(.9, 1)) : 1.0;
                final tip = Offset(size * .47, size * .08);
                return Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TapRings(tip, size * .42, [
                        (Offset.zero, part(press, press + .3, Curves.easeOut)),
                        if (drags) (widget.drag, part(release, release + .24, Curves.easeOut)),
                      ]),
                    ),
                  ),
                  Positioned(
                    left: tip.dx - size * .13,
                    top: tip.dy - size * .06,
                    width: size,
                    height: size * .954,
                    child: Transform.translate(
                      offset: carried + Offset(size * .16, size * .2) * away,
                      child: Transform.rotate(
                        angle: -.12 * down + .1 * away,
                        alignment: const Alignment(.8, .9),
                        child: Transform.scale(
                          scale: 1 - .1 * down,
                          alignment: const Alignment(-.74, -.88),
                          child: Opacity(opacity: fade, child: hand),
                        ),
                      ),
                    ),
                  ),
                ]);
              },
              child: Image.asset('assets/images/people/glove.webp',
                  fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            ),
          ),
        ),
      );
}

/// Rings that spread from the fingertip when the hand presses or lets go.
class _TapRings extends CustomPainter {
  const _TapRings(this.tip, this.radius, this.rings);
  final Offset tip;
  final double radius;
  final List<(Offset, double)> rings;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (at, t) in rings) {
      if (t <= 0 || t >= 1) continue;
      for (final (color, width) in [(Colors.white, .2), (const Color(0xFFFFC400), .11)]) {
        canvas.drawCircle(
            tip + at,
            radius * (.2 + .8 * t),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = radius * width * (1 - t * .5)
              ..color = color.withValues(alpha: 1 - t));
      }
    }
  }

  @override
  bool shouldRepaint(_TapRings old) => true;
}
