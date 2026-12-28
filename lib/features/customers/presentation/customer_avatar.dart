import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sketch/sketch.dart';
import '../data/customers_data.dart';
import '../domain/entities/customer.dart';
import 'character_art.dart';

final _specById = {for (final s in characterSpecs) s.characterId: s};

CharacterSpec characterSpecFor(String id) => _specById[id] ?? characterSpecs.first;

/// Animated character. A single controller drives pose-specific motion.
class CustomerAvatar extends StatefulWidget {
  const CustomerAvatar({
    super.key,
    required this.characterId,
    this.pose = CustomerPose.idle,
    this.variant = AgeVariant.adult,
    this.height = 220,
    this.animate = true,
  });

  final String characterId;
  final CustomerPose pose;
  final AgeVariant variant;
  final double height;
  final bool animate;

  @override
  State<CustomerAvatar> createState() => _CustomerAvatarState();
}

class _CustomerAvatarState extends State<CustomerAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void didUpdateWidget(CustomerAvatar old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_c.isAnimating) _c.repeat();
    if (!widget.animate && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = CharacterPainter(
        characterSpecFor(widget.characterId), widget.pose, widget.variant);
    final h = widget.height;
    final art = SketchArt(painter, width: h * 100 / 140, height: h);
    return AnimatedBuilder(
      animation: _c,
      child: art,
      builder: (context, child) {
        final t = _c.value * 2 * math.pi;
        var dy = 0.0, dx = 0.0, rot = 0.0, sy = 1.0;
        switch (widget.pose) {
          case CustomerPose.idle:
          case CustomerPose.waiting:
          case CustomerPose.shopping:
            sy = 1 + math.sin(t) * .012;
          case CustomerPose.walking:
          case CustomerPose.pushingTrolley:
          case CustomerPose.carryingBasket:
            dy = -math.sin(t * 2).abs() * h * .025;
            rot = math.sin(t) * .04;
          case CustomerPose.happy:
            dy = -math.sin(t * 2).abs() * h * .07;
          case CustomerPose.surprised:
            sy = 1 + math.sin(t * 3).abs() * .03;
          case CustomerPose.thankful:
            rot = math.sin(t).abs() * .12;
          case CustomerPose.leaving:
            rot = math.sin(t * 2) * .05;
            dx = math.sin(t) * h * .01;
        }
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateZ(rot)
              ..scaleByDouble(1, sy, 1, 1),
            child: child,
          ),
        );
      },
    );
  }
}
