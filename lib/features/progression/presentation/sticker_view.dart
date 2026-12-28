import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sketch/palette.dart';
import '../../../shared/art/deco_art.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';

/// A sticker: the customer's portrait in a round die-cut frame.
class StickerView extends ConsumerWidget {
  const StickerView({super.key, required this.stickerId, this.size = 140, this.earned = true});
  final String stickerId;
  final double size;
  final bool earned;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customerId = stickerId.replaceFirst('thanks_', '');
    final s = ref.watch(gameServicesProvider);
    final customer = s.customers.exists(customerId) ? s.customers[customerId] : null;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: earned ? Palette.white : Palette.beige,
            border: Border.all(color: earned ? Palette.cheese : Palette.grey, width: size * .05),
            boxShadow: const [BoxShadow(color: Palette.paperShadow, blurRadius: 6, offset: Offset(2, 3))],
          ),
        ),
        if (customer != null)
          ClipOval(
            child: Opacity(
              opacity: earned ? 1 : .25,
              child: Padding(
                padding: EdgeInsets.only(top: size * .1),
                child: CustomerAvatar(
                    characterId: customer.characterId, variant: customer.variant,
                    pose: CustomerPose.happy, height: size * 1.1, animate: false),
              ),
            ),
          ),
        if (!earned) SizedBox.square(dimension: size * .4, child: const CustomPaint(painter: LockPainter())),
      ]),
    );
  }
}
