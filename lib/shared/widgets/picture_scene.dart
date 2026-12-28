import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/audio/audio_manager.dart';

/// Dark brown used for lettering in the illustrated screens.
const pictureInk = Color(0xFF4A1C10);

/// Bold rounded lettering, like the words in the pictures.
TextStyle pictureType(double size, {Color color = pictureInk, double weight = 600, double width = 84, List<Shadow>? shadows}) =>
    TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      height: 1.05,
      color: color,
      shadows: shadows,
      fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
    );

/// Places a full-screen picture on any landscape screen. The whole original
/// picture is always visible; taller screens reveal the extra rows painted
/// above and below it, and anything beyond that is a slight stretch.
///
/// [frame] is the picture inside its drawn device frame, in source pixels;
/// [above] and [below] are the rows the art builder added around it.
class PictureFit {
  PictureFit(Size s, {required this.frame, required this.above, required this.below, double belowShare = .25})
      : sx = s.width / frame.width {
    final rows = (s.height / sx).clamp(frame.height, above + frame.height + below);
    sy = s.height / rows;
    final extra = rows - frame.height;
    // Never ask for more rows on either side than were painted.
    final bottom = (extra * belowShare).clamp(math.max(0.0, extra - above), below);
    _shown = extra - bottom;
  }

  final Rect frame;
  final double above, below, sx;
  late final double sy;
  late final double _shown;

  /// Where the whole extended picture goes.
  Rect get scene => Rect.fromLTWH(
      0, (_shown - above) * sy, frame.width * sx, (above + frame.height + below) * sy);

  /// Screen position of a rect given in source pixels.
  Rect rect(Rect r) => Rect.fromLTRB((r.left - frame.left) * sx, (r.top - frame.top + _shown) * sy,
      (r.right - frame.left) * sx, (r.bottom - frame.top + _shown) * sy);
}

/// A cut-out of the picture that grows when pressed. It grows rather than
/// shrinks because the same button is also part of the scene behind it.
class PictureButton extends ConsumerStatefulWidget {
  const PictureButton({super.key, required this.asset, required this.label, required this.onTap, this.sound = Sfx.pop, this.text});
  final String asset;
  final String label;
  final VoidCallback onTap;
  final Sfx sound;
  final String? text;

  @override
  ConsumerState<PictureButton> createState() => _PictureButtonState();
}

class _PictureButtonState extends ConsumerState<PictureButton> {
  bool _down = false;

  void _tap() {
    ref.read(audioProvider)
      ..play(widget.sound)
      ..tap();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        excludeSemantics: true,
        onTap: _tap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) {
            setState(() => _down = false);
            _tap();
          },
          child: AnimatedScale(
            scale: _down ? 1.07 : 1,
            duration: const Duration(milliseconds: 90),
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(widget.asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              if (widget.text case final text?)
                LayoutBuilder(
                  builder: (context, b) => Padding(
                    padding: EdgeInsets.fromLTRB(b.maxWidth * .46, 0, b.maxWidth * .07, b.maxHeight * .06),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: OutlinedText(text,
                          size: b.maxHeight * .36, fill: Colors.white, outline: pictureInk, stroke: b.maxHeight * .06),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// Chunky outlined lettering to match the words drawn in the picture.
class OutlinedText extends StatelessWidget {
  const OutlinedText(this.text, {super.key, required this.size, required this.fill, required this.outline, required this.stroke});
  final String text;
  final double size, stroke;
  final Color fill, outline;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: kFont, fontSize: size, height: 1.1);
    return Stack(children: [
      Text(text,
          style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = stroke
                ..strokeJoin = StrokeJoin.round
                ..color = outline)),
      Text(text, style: style.copyWith(color: fill)),
    ]);
  }
}

/// Breathes gently while [on], to say "press me".
class Breathe extends StatefulWidget {
  const Breathe({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<Breathe> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  void _sync() => widget.on ? _c.repeat(reverse: true) : _c.reset();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Breathe old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _c.drive(Tween(begin: 1.0, end: 1.05).chain(CurveTween(curve: Curves.easeInOut))), child: widget.child);
}
