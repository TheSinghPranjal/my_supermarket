import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/checkout_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';
import '../../products/presentation/product_art.dart';
import '../domain/weighing.dart';

class WeighingScene extends ConsumerStatefulWidget {
  const WeighingScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<WeighingScene> createState() => _WeighingSceneState();
}

class _WeighingSceneState extends ConsumerState<WeighingScene> {
  final _scaleKey = GlobalKey();
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  void _place(String id, Offset? from) {
    final o = c.placeOnScale(id);
    final audio = ref.read(audioProvider);
    final p = c.product(id);
    switch (o) {
      case WeighOutcome.placed:
        audio.play(Sfx.place);
        if (from != null) {
          FlyingProduct.fly(context, p, from, FlyingProduct.centerOf(_scaleKey), size: 90 * context.u);
        }
      case WeighOutcome.tooMany:
        GentleHint.show(context, 'All the ${p.nameFor(2).toLowerCase()} are already on the scale!', ref: ref);
      case WeighOutcome.alreadyWeighed:
        GentleHint.show(context, 'The ${p.nameFor(2).toLowerCase()} already have a label.', ref: ref);
      default:
        break;
    }
  }

  void _weigh() {
    final r = c.pressWeigh();
    final audio = ref.read(audioProvider);
    switch (r.outcome) {
      case WeighOutcome.weighed:
        audio.play(Sfx.scale);
        audio.play(Sfx.receipt);
        final junior = ref.read(gameControllerProvider).progress.isJunior;
        GentleHint.show(context, junior ? 'Label printed!' : 'That weighs ${ProduceScaleService.format(r.grams)}!',
            color: Palette.mint, ref: ref);
      case WeighOutcome.notEnough:
        audio.play(Sfx.oops);
        GentleHint.show(context, 'Put all of them on the scale!', ref: ref);
      case WeighOutcome.tooMany:
        audio.play(Sfx.oops);
        GentleHint.show(context, 'Weigh one kind of fruit or vegetable at a time.', ref: ref);
      default:
        GentleHint.show(context, 'Put some produce on the scale first.', ref: ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    final trolley = run?.session?.trolley;
    if (run == null || trolley == null) return const SizedBox.shrink();
    final w8 = run.weighing;
    final items = s.scale.itemsToWeigh(trolley);
    final junior = progress.isJunior;
    final onScale = w8.onScale;
    final grams = s.scale.currentGrams(w8);
    final current = onScale.isEmpty ? null : onScale.keys.first;
    final target = current == null ? 0 : s.scale.gramsFor(current, trolley.quantityOf(current));
    final allDone = s.scale.allWeighed(w8, trolley);
    final customer = s.customers[run.session!.customerId];

    return SceneScaffold(
      background: AisleBackgroundPainter(Palette.green, s.progression.lookFor(progress)),
      title: widget.title ?? 'Weighing Scale',
      onHome: widget.onHome,
      actions: [RoundSketchButton(SketchIconType.help, size: .8, semantic: 'Help me', onTap: c.weighHelp)],
      child: Row(children: [
        // Produce to weigh
        SizedBox(
          width: context.screen.width * .3,
          child: ListView(padding: EdgeInsets.all(14 * u), children: [
            Text('Weigh these:', style: context.ts(38)),
            for (final id in items)
              Padding(
                padding: EdgeInsets.only(bottom: 10 * u),
                child: SketchPanel(
                  color: w8.weighed.containsKey(id) ? Palette.mint : Palette.white,
                  padding: EdgeInsets.all(10 * u),
                  child: Row(children: [
                    for (var i = 0; i < trolley.quantityOf(id) - (onScale[id] ?? 0) && !w8.weighed.containsKey(id); i++)
                      if (i < 4)
                        Draggable<String>(
                          data: id,
                          feedback: ProductArt(s.catalog[id], size: 90 * u),
                          child: GestureDetector(
                            onTapUp: (d) => _place(id, d.globalPosition),
                            child: ProductArt(s.catalog[id], size: 70 * u),
                          ),
                        ),
                    if (w8.weighed.containsKey(id)) ...[
                      ProductArt(s.catalog[id], size: 70 * u),
                      SizedBox(width: 8 * u),
                      _Label(text: junior ? 'Done!' : ProduceScaleService.format(w8.weighed[id]!)),
                    ],
                    const Spacer(),
                    Text('× ${trolley.quantityOf(id)}', style: context.ts(30)),
                  ]),
                ),
              ),
            if (!junior && w8.labels.length >= 2) ...[
              SizedBox(height: 8 * u),
              Builder(builder: (context) {
                final heavy = w8.labels.reduce((a, b) => a.grams >= b.grams ? a : b);
                final light = w8.labels.reduce((a, b) => a.grams <= b.grams ? a : b);
                return Text(
                    'Heaviest: ${s.catalog[heavy.productId].nameFor(2)}\nLightest: ${s.catalog[light.productId].nameFor(2)}',
                    style: context.ts(28, color: Palette.darkGreen));
              }),
            ],
          ]),
        ),
        // The scale
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            DragTarget<String>(
              onAcceptWithDetails: (d) => _place(d.data, null),
              builder: (_, cand, _) => SizedBox(
                key: _scaleKey,
                width: 600 * u,
                height: 520 * u,
                child: Stack(children: [
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: grams.toDouble()),
                      duration: const Duration(milliseconds: 600),
                      builder: (_, g, _) => CustomPaint(
                        painter: ScalePainter(
                          fill: target == 0 ? 0 : g / target,
                          display: ProduceScaleService.format(g.round()),
                          target: junior ? null : (target == 0 ? null : 1),
                          showNumbers: !junior,
                        ),
                      ),
                    ),
                  ),
                  // Produce sitting on the plate
                  Positioned(
                    left: 40 * u,
                    right: 40 * u,
                    top: 40 * u,
                    height: 160 * u,
                    child: Center(
                      child: Wrap(alignment: WrapAlignment.center, children: [
                        for (final e in onScale.entries)
                          for (var i = 0; i < e.value; i++)
                            GestureDetector(
                              onTap: () => c.takeOffScale(e.key),
                              child: ProductArt(s.catalog[e.key], size: 80 * u),
                            ),
                      ]),
                    ),
                  ),
                  // Big weigh button area over the painted red button
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 8 * u,
                    child: Center(
                      child: SketchButton(label: 'Weigh', icon: SketchIconType.scale, color: Palette.tomato, sound: Sfx.scale, onTap: _weigh),
                    ),
                  ),
                  if (cand.isNotEmpty) Positioned.fill(child: Container(color: Palette.sun.withValues(alpha: .15))),
                ]),
              ),
            ),
            if (current != null && !junior)
              Text('Target: ${ProduceScaleService.format(target)} for ${trolley.quantityOf(current)} ${s.catalog[current].nameFor(trolley.quantityOf(current)).toLowerCase()}',
                  style: context.ts(32)),
          ]),
        ),
        // Customer + done
        SizedBox(
          width: context.screen.width * .2,
          child: Column(children: [
            const Spacer(),
            CustomerAvatar(characterId: customer.characterId, variant: customer.variant,
                pose: allDone ? CustomerPose.happy : CustomerPose.waiting, height: 280 * u),
            SizedBox(height: 12 * u),
            SketchButton(
              label: 'Next',
              icon: SketchIconType.arrowRight,
              color: Palette.green,
              enabled: allDone,
              onTap: () {
                if (!c.finishWeighing()) GentleHint.show(context, 'Weigh everything first!', ref: ref);
              },
            ),
            SizedBox(height: 20 * u),
          ]),
        ),
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.translate(offset: Offset(0, (1 - t) * 20), child: Opacity(opacity: t.clamp(0, 1), child: child)),
        child: SketchPanel(
          color: Palette.sun,
          padding: EdgeInsets.symmetric(horizontal: 12 * context.u, vertical: 4 * context.u),
          child: Text(text, style: context.ts(30)),
        ),
      );
}
