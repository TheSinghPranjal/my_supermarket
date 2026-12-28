import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shopping/presentation/aisle_art.dart' show BrightArt;
import '../domain/entities/customer.dart';
import 'customer_avatar.dart';

/// Artwork cut by tools/build_people_art.py.
const _dir = 'assets/images/people';

/// Turns a cut-out hand to and fro around [pivot], with a rest between waves.
class WavingHand extends StatefulWidget {
  const WavingHand({super.key, required this.pivot, required this.child, this.angle = .16});
  final Alignment pivot;
  final double angle;
  final Widget child;
  @override
  State<WavingHand> createState() => _WavingHandState();
}

class _WavingHandState extends State<WavingHand> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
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
        builder: (_, child) {
          // Three swings that swell and fade, then a pause.
          final t = (_c.value / .55).clamp(0.0, 1.0);
          return Transform.rotate(
            angle: math.sin(t * math.pi * 6) * math.sin(t * math.pi) * widget.angle,
            alignment: widget.pivot,
            child: child,
          );
        },
      );
}

/// A customer at a counter: breathing and swaying a little, waving a hand
/// where the picture has a free one, and hopping when [happy]. Fills its box
/// from the bottom up.
class Shopper extends StatefulWidget {
  const Shopper({super.key, required this.characterId, this.variant = AgeVariant.adult, this.happy = false, this.pose, this.counter = false, this.joy = false, this.feet = false});
  final String characterId;
  final AgeVariant variant;
  final bool happy;

  /// Pose for customers who are still drawn in the sketch style.
  final CustomerPose? pose;

  /// Leaning on a counter: only the upper half shows.
  final bool counter;

  /// The celebrating picture, where there is one.
  final bool joy;

  /// Standing in the open, so the picture must include the feet.
  final bool feet;

  @override
  State<Shopper> createState() => _ShopperState();
}

class _ShopperState extends State<Shopper> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _picture(String path) => Image.asset(path, filterQuality: FilterQuality.medium, excludeFromSemantics: true);

  /// A picture in two layers; [pivot] is the wrist, in canvas pixels. The hand
  /// moves behind the body, or before it when it is [inFront].
  Widget _layers(String name, Size size, Offset pivot, {bool inFront = false}) => SizedBox.fromSize(
        size: size,
        child: Stack(children: [
          if (inFront) _picture('$_dir/${name}_body.webp'),
          WavingHand(
            pivot: Alignment(pivot.dx / size.width * 2 - 1, pivot.dy / size.height * 2 - 1),
            angle: widget.happy ? .26 : .16,
            child: _picture('$_dir/${name}_hand.webp'),
          ),
          if (!inFront) _picture('$_dir/${name}_body.webp'),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final body = switch (widget.characterId) {
      'milo' when widget.joy => _layers('milo_joy', const Size(752, 948), const Offset(612, 505)),
      'milo' when widget.feet => _picture('assets/images/briefing/milo_cut.webp'),
      'milo' => _layers('milo', const Size(616, 794), const Offset(142, 455)),
      'ollie' => _layers('ollie', const Size(548, 576), const Offset(361, 332)),
      'poppy' => _layers('poppy', const Size(580, 764), const Offset(134, 388)),
      'coco' => _layers('coco', const Size(560, 680), const Offset(374, 425), inFront: true),
      'bella' => _picture('assets/images/briefing/bella.webp'),
      'tutu' => _picture('$_dir/tutu.webp'),
      'kiki' => _picture('$_dir/${widget.counter ? 'kiki_half' : 'kiki'}.webp'),
      final id => BrightArt(
          child: CustomerAvatar(
              characterId: id,
              variant: widget.variant,
              pose: widget.pose ?? (widget.happy ? CustomerPose.happy : CustomerPose.waiting),
              height: 340),
        ),
    };
    return AnimatedBuilder(
      animation: _c,
      child: FittedBox(alignment: Alignment.bottomCenter, child: body),
      builder: (_, child) {
        final a = _c.value * math.pi * 2;
        final hop = widget.happy && !widget.counter ? math.max(0.0, math.sin(a * 2)) : 0.0;
        return FractionalTranslation(
          translation: Offset(0, -hop * .035),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateZ(widget.counter ? 0 : math.sin(a) * .014)
              ..scaleByDouble(1 - math.sin(a * 2) * .004, 1 + math.sin(a * 2) * .009, 1, 1),
            child: child,
          ),
        );
      },
    );
  }
}
