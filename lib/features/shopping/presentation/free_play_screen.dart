import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';

/// Free shopping: choose a shopper, or play a station mini-game.
class FreePlayScreen extends ConsumerWidget {
  const FreePlayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final c = ref.read(gameControllerProvider.notifier);
    final stations = [
      ('sort', 'Sorting', SketchIconType.check, Palette.sky),
      ('clean', 'Cleaning', SketchIconType.broom, Palette.mint),
      ('claw', 'Toy Claw', SketchIconType.hand, Palette.purple),
      ('popcorn', 'Popcorn', SketchIconType.sparkle, Palette.tomato),
      ('giftwrap', 'Gift Wrap', SketchIconType.gift, Palette.pink),
      ('samples', 'Bakery Samples', SketchIconType.slice, Palette.cheese),
      ('flowers', 'Flower Stall', SketchIconType.flower, Palette.lilac),
    ];
    return SceneScaffold(
      background: AisleBackgroundPainter(Palette.sky, s.progression.lookFor(progress)),
      title: 'Free Shopping',
      onHome: () => context.go('/'),
      child: Column(children: [
        SizedBox(height: 10 * u),
        SketchPanel(
          color: Palette.white,
          padding: EdgeInsets.symmetric(horizontal: 24 * u, vertical: 4 * u),
          child: Text('Who is shopping today? Pick anything you like!', style: context.ts(38)),
        ),
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.all(16 * u),
            children: [
              for (final cust in s.customers.shoppers)
                GestureDetector(
                  onTap: () {
                    ref.read(audioProvider).play(Sfx.greet);
                    if (c.run != null) c.abandonRun();
                    c.startFreePlay(cust.customerId);
                    context.push('/play');
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8 * u),
                    child: SketchPanel(
                      color: Palette.cream,
                      seed: cust.customerId.hashCode,
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        CustomerAvatar(characterId: cust.characterId, variant: cust.variant, pose: CustomerPose.pushingTrolley, height: 300 * u),
                        Text(cust.name, style: context.ts(32)),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: 14 * u),
          child: Wrap(spacing: 14 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
            for (final st in stations)
              SketchButton(label: st.$2, icon: st.$3, color: st.$4, size: .8, onTap: () => context.push('/minigame/${st.$1}')),
            SketchButton(label: 'Store Room', icon: SketchIconType.truck, color: Palette.orange, size: .8, onTap: () => context.push('/warehouse')),
          ]),
        ),
      ]),
    );
  }
}
