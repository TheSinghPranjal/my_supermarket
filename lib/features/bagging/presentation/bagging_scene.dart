import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/fixtures_art.dart';
import '../../../shared/art/checkout_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../checkout/domain/checkout.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';
import '../domain/bagging.dart';

Color bagColor(BagGroup g) => switch (g) {
      BagGroup.fresh => Palette.green,
      BagGroup.bakerySnacks => Palette.cheese,
      BagGroup.cold => Palette.sky,
      BagGroup.home => Palette.purple,
    };

class BaggingScene extends ConsumerStatefulWidget {
  const BaggingScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<BaggingScene> createState() => _BaggingSceneState();
}

class _BaggingSceneState extends ConsumerState<BaggingScene> {
  final _wiggle = <String, int>{};
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  void _drop(CheckoutUnit unit, ShoppingBag bag) {
    final o = c.placeInBag(unit.unitId, bag.bagId);
    final audio = ref.read(audioProvider);
    final p = c.product(unit.productId);
    switch (o) {
      case BagOutcome.placed:
        audio.play(Sfx.bag);
        audio.bump();
      case BagOutcome.wrongBag:
        audio.play(Sfx.oops);
        setState(() => _wiggle[bag.bagId] = (_wiggle[bag.bagId] ?? 0) + 1);
        GentleHint.show(context, '${p.name} goes in the ${BaggingService.bagTitle(p.category.bagGroup).toLowerCase()} bag.', ref: ref);
      case BagOutcome.heavyOnFragile:
        audio.play(Sfx.oops);
        setState(() => _wiggle[bag.bagId] = (_wiggle[bag.bagId] ?? 0) + 1);
        GentleHint.show(context, 'Careful! ${p.name} is heavy. Pack heavy things first, then soft ones on top.', ref: ref);
      case BagOutcome.bagFull:
        GentleHint.show(context, 'That bag is full!', ref: ref);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    final b = run?.bagging;
    if (run == null || b == null) return const SizedBox.shrink();
    final customer = s.customers[run.session?.customerId ?? 'milo'];
    final junior = progress.isJunior;
    final suggestion = junior && b.unpacked.isNotEmpty ? s.bagging.suggestBag(b, b.unpacked.first.unitId) : null;

    return SceneScaffold(
      background: CheckoutScenePainter(s.progression.lookFor(progress)),
      title: widget.title ?? 'Pack the Bags',
      onHome: widget.onHome,
      actions: [RoundSketchButton(SketchIconType.help, size: .8, semantic: 'Help me', onTap: c.bagHelp)],
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(children: [
          Positioned(left: 0, right: 0, top: h * .58, bottom: 0, child: const CustomPaint(painter: CounterPainter())),
          // Items waiting on the counter
          Positioned(
            left: w * .02,
            right: w * .2,
            top: h * .02,
            height: h * .28,
            child: SketchPanel(
              color: Palette.white,
              child: Column(children: [
                Text(b.unpacked.isEmpty ? 'All packed!' : 'Drag each item into the right bag', style: context.ts(34)),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final unit in b.unpacked)
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4 * u),
                          child: _UnitChip(product: s.catalog[unit.productId], unit: unit, size: h * .15, showTags: !junior),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          // Bags
          Positioned(
            left: w * .02,
            right: w * .2,
            top: h * .33,
            bottom: h * .03,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final bag in b.bags)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8 * u),
                    child: DragTarget<CheckoutUnit>(
                      onAcceptWithDetails: (d) => _drop(d.data, bag),
                      builder: (_, cand, _) => Wiggle(
                        trigger: _wiggle[bag.bagId] ?? 0,
                        child: AnimatedScale(
                          scale: cand.isNotEmpty ? 1.06 : 1,
                          duration: const Duration(milliseconds: 150),
                          child: _BagView(
                            bag: bag,
                            glow: suggestion == bag.bagId,
                            catalog: (id) => s.catalog[id],
                            productOf: b.productOf,
                            onTapItem: c.unbag,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          // Customer + hand over
          Positioned(
            right: w * .01,
            bottom: h * .02,
            width: w * .18,
            child: Column(children: [
              CustomerAvatar(characterId: customer.characterId, variant: customer.variant,
                  pose: b.allBagged ? CustomerPose.thankful : CustomerPose.waiting, height: h * .45),
              SizedBox(height: 8 * u),
              SketchButton(
                label: 'Hand over',
                icon: SketchIconType.bag,
                color: Palette.green,
                enabled: b.allBagged,
                sound: Sfx.thanks,
                onTap: () {
                  if (!c.handOverBags()) GentleHint.show(context, 'Pack every item first!', ref: ref);
                },
              ),
            ]),
          ),
        ]);
      }),
    );
  }
}

class _UnitChip extends StatelessWidget {
  const _UnitChip({required this.product, required this.unit, required this.size, required this.showTags});
  final ProductDefinition product;
  final CheckoutUnit unit;
  final double size;
  final bool showTags;
  @override
  Widget build(BuildContext context) {
    final art = Column(mainAxisSize: MainAxisSize.min, children: [
      ProductArt(product, size: size),
      if (showTags && (product.heavy || product.fragile))
        Text(product.heavy ? 'heavy' : 'gentle', style: context.ts(20, color: product.heavy ? Palette.wood : Palette.tomato)),
    ]);
    return Draggable<CheckoutUnit>(
      data: unit,
      feedback: ProductArt(product, size: size * 1.1),
      childWhenDragging: Opacity(opacity: .3, child: art),
      child: art,
    );
  }
}

class _BagView extends StatelessWidget {
  const _BagView({required this.bag, required this.glow, required this.catalog, required this.productOf, required this.onTapItem});
  final ShoppingBag bag;
  final bool glow;
  final ProductDefinition Function(String) catalog;
  final String? Function(String unitId) productOf;
  final void Function(String unitId) onTapItem;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    return LayoutBuilder(builder: (context, box) {
      final item = box.maxWidth * .28;
      return Stack(alignment: Alignment.bottomCenter, children: [
        if (glow)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Palette.sun.withValues(alpha: .7), Palette.sun.withValues(alpha: 0)]),
              ),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(painter: ShoppingBagPainter(bagColor(bag.category), title: BaggingService.bagTitle(bag.category))),
        ),
        // Items peeking out of the top of the bag
        Positioned(
          top: box.maxHeight * .08,
          left: box.maxWidth * .1,
          right: box.maxWidth * .1,
          child: Wrap(alignment: WrapAlignment.center, children: [
            for (final unitId in bag.products.reversed.take(6))
              GestureDetector(
                onTap: () => onTapItem(unitId),
                child: ProductArt(catalog(productOf(unitId) ?? 'apple'), size: item),
              ),
          ]),
        ),
        Positioned(
          bottom: 8 * u,
          child: Text('${bag.products.length}/${bag.capacity}', style: context.ts(28)),
        ),
      ]);
    });
  }
}
