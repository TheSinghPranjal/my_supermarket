import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/art/checkout_art.dart';
import '../../../shared/art/deco_art.dart';
import '../../../shared/art/fixtures_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../minigames/presentation/minigames.dart';
import '../../products/presentation/product_art.dart';
import '../../progression/data/progression_data.dart';
import '../../progression/domain/progression_services.dart';

/// Spend Happy Coins on upgrades and decorations; switch decorations on/off.
class StoreManagerScreen extends ConsumerStatefulWidget {
  const StoreManagerScreen({super.key});
  @override
  ConsumerState<StoreManagerScreen> createState() => _StoreManagerScreenState();
}

class _StoreManagerScreenState extends ConsumerState<StoreManagerScreen> {
  bool _decor = false;

  void _buy(StoreItem item) {
    final c = ref.read(gameControllerProvider.notifier);
    final audio = ref.read(audioProvider);
    switch (c.buyItem(item.id)) {
      case PurchaseOutcome.bought:
        audio.play(Sfx.register);
        audio.play(Sfx.sparkle);
        GentleHint.show(context, 'Hooray! ${item.name} is ready!', color: Palette.mint, ref: ref);
      case PurchaseOutcome.notEnoughCoins:
        GentleHint.show(context, 'Play more levels to earn Happy Coins!', ref: ref);
      case PurchaseOutcome.needMoreStars:
        GentleHint.show(context, 'Collect ${item.starsNeeded} stars to unlock this.', ref: ref);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final look = s.progression.lookFor(progress);
    final items = _decor ? storeDecorations : storeUpgrades;

    return SceneScaffold(
      background: const PaperPainter(tint: Palette.cream, key: 'manager'),
      title: 'My Store',
      onHome: () => context.go('/'),
      child: Row(children: [
        // Live preview of the shop front
        SizedBox(
          width: context.screen.width * .36,
          child: Padding(
            padding: EdgeInsets.all(16 * u),
            child: Column(children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: SketchPanel(
                  padding: EdgeInsets.all(6 * u),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12 * u),
                    child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: ExteriorPainter(look))),
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment(0, look.secondFloor ? -.32 : -.36),
                          child: FractionallySizedBox(
                            widthFactor: .36,
                            heightFactor: .08,
                            child: FittedBox(child: Text('MY SUPERMARKET', style: context.ts(40, color: Palette.tomato))),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              SizedBox(height: 10 * u),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: SketchPanel(
                  padding: EdgeInsets.all(6 * u),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12 * u),
                    child: CustomPaint(painter: AisleBackgroundPainter(Palette.green, look)),
                  ),
                ),
              ),
            ]),
          ),
        ),
        Expanded(
          child: Column(children: [
            SizedBox(height: 10 * u),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SketchButton(label: 'Upgrades', icon: SketchIconType.store, size: .8,
                  color: !_decor ? Palette.cheese : Palette.beige, onTap: () => setState(() => _decor = false)),
              SizedBox(width: 12 * u),
              SketchButton(label: 'Decorations', icon: SketchIconType.sparkle, size: .8,
                  color: _decor ? Palette.cheese : Palette.beige, onTap: () => setState(() => _decor = true)),
            ]),
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.all(16 * u),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420 * u,
                  mainAxisExtent: 330 * u,
                  crossAxisSpacing: 14 * u,
                  mainAxisSpacing: 14 * u,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  final owned = progress.storeUpgrades.contains(item.id) || progress.decorationItems.contains(item.id);
                  final on = s.progression.isDecorationOn(progress, item.id);
                  final can = s.progression.canBuy(progress, item.id);
                  return SketchPanel(
                    color: owned ? Palette.mint : Palette.white,
                    seed: i + 40,
                    padding: EdgeInsets.all(12 * u),
                    child: Column(children: [
                      Row(children: [
                        if (item.iconProductId != null)
                          ProductArt(s.catalog[item.iconProductId!], size: 90 * u)
                        else if (_upgradeArt(item.id) != null)
                          SizedBox(width: 90 * u, height: 80 * u, child: CustomPaint(painter: _upgradeArt(item.id)))
                        else
                          DecorationIcon(id: item.id, color: item.color, size: 90 * u),
                        SizedBox(width: 8 * u),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.ts(30, height: 1)),
                            Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.ts(22, height: 1.05)),
                          ]),
                        ),
                      ]),
                      const Spacer(),
                      if (!owned) ...[
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SizedBox.square(dimension: 36 * u, child: const CustomPaint(painter: CoinIconPainter())),
                          Text(' ${item.cost}', style: context.ts(32)),
                          if (item.starsNeeded > 0) ...[
                            SizedBox(width: 12 * u),
                            SizedBox.square(dimension: 36 * u, child: const CustomPaint(painter: StarIconPainter())),
                            Text(' ${item.starsNeeded}', style: context.ts(32)),
                          ],
                        ]),
                        SizedBox(height: 6 * u),
                        SketchButton(
                          label: can == PurchaseOutcome.bought ? 'Buy' : 'Not yet',
                          size: .65,
                          color: can == PurchaseOutcome.bought ? Palette.green : Palette.beige,
                          onTap: () => _buy(item),
                        ),
                      ] else if (item.kind == UpgradeKind.decoration)
                        SketchButton(
                          label: on ? 'On' : 'Off',
                          icon: on ? SketchIconType.check : SketchIconType.close,
                          size: .65,
                          color: on ? Palette.green : Palette.beige,
                          onTap: () => ref.read(gameControllerProvider.notifier).toggleDecoration(item.id, !on),
                        )
                      else
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SketchIcon(SketchIconType.check, size: 40 * u, color: Palette.darkGreen),
                          Text(' Built!', style: context.ts(32, color: Palette.darkGreen)),
                        ]),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

CustomPainter? _upgradeArt(String id) => switch (id) {
      'big_trolley' => const TrolleyBackPainter(big: true),
      'bigger_warehouse' => const DeliveryBoxPainter(tint: Palette.orange),
      'second_checkout' => const RegisterPainter(display: '2'),
      'second_floor' => const StorageRackPainter(2),
      _ => null,
    };
