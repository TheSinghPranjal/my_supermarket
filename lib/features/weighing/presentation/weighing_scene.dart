import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/presentation/shopper.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../shopping/presentation/aisle_art.dart' show AisleProduct;
import '../domain/weighing.dart';

/// Artwork cut by tools/build_weigh_art.py; rects below are in pixels of the
/// original picture (assets/source/weigh.png).
const _dir = 'assets/images/weigh';
const _ink = Color(0xFF3F0A4E);

/// The scale reads in kilograms, like the one in the picture.
String _kg(num grams) => '${(grams / 1000).toStringAsFixed(2)} kg';

/// The weighing counter: every kind of loose produce goes on the scale and
/// gets its label.
class WeighingScene extends ConsumerStatefulWidget {
  const WeighingScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<WeighingScene> createState() => _WeighingSceneState();
}

class _WeighingSceneState extends ConsumerState<WeighingScene> {
  final _plateKey = GlobalKey();
  double _scale = 1;

  /// The kind the child picked to weigh next, when there are several.
  String? _picked;

  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in ['scene', 'home', 'help', 'weigh', 'next', 'crate', 'sign']) {
      precacheImage(AssetImage('$_dir/$n.webp'), context);
    }
  }

  void _place(String id, Offset? from) {
    final o = c.placeOnScale(id);
    final audio = ref.read(audioProvider);
    final p = c.product(id);
    switch (o) {
      case WeighOutcome.placed:
        audio.play(Sfx.place);
        if (from != null) {
          final size = 130 * _scale;
          FlyingProduct.fly(context, p, from, FlyingProduct.centerOf(_plateKey), size: size, picture: AisleProduct(p, size: size));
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
        GentleHint.show(context, junior ? 'Label printed!' : 'That weighs ${_kg(r.grams)}!', color: Palette.mint, ref: ref);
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

  void _next() {
    if (!c.finishWeighing()) GentleHint.show(context, 'Weigh everything first!', ref: ref);
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    final trolley = run?.session?.trolley;
    if (run == null || trolley == null) return const SizedBox.shrink();
    final w8 = run.weighing;
    final kinds = s.scale.itemsToWeigh(trolley);
    if (kinds.isEmpty) return const SizedBox.shrink();
    final junior = progress.isJunior;
    final done = s.scale.allWeighed(w8, trolley);
    final waiting = [for (final id in kinds) if (!w8.weighed.containsKey(id)) id];
    // What is on the scale comes first, then the child's choice, then the list.
    final current = w8.onScale.keys.firstOrNull ??
        (waiting.contains(_picked) ? _picked! : waiting.firstOrNull ?? (kinds.contains(_picked) ? _picked! : kinds.last));
    final product = s.catalog[current];
    final need = trolley.quantityOf(current);
    final placed = w8.onScale[current] ?? 0;
    final weighed = w8.weighed[current];
    final onPlate = [for (final e in w8.onScale.entries) for (var i = 0; i < e.value; i++) e.key];
    final ready = placed == need && w8.onScale.length == 1;
    final customer = s.customers[run.session!.customerId];

    // Words between stars are picked out in yellow.
    String tip() {
      if (done && !junior && w8.labels.length >= 2) {
        final heavy = w8.labels.reduce((a, b) => a.grams >= b.grams ? a : b);
        final light = w8.labels.reduce((a, b) => a.grams <= b.grams ? a : b);
        return 'Heaviest: *${s.catalog[heavy.productId].nameFor(2)}*   Lightest: *${s.catalog[light.productId].nameFor(2)}*';
      }
      if (done) return 'All weighed! Press *Next*.';
      if (ready) return 'Now press *Weigh*!';
      final what = '$need ${product.nameFor(need).toLowerCase()}';
      return junior ? 'Put *$what* on the scale' : 'Target: *${_kg(s.scale.gramsFor(current, need))}* for *$what*';
    }

    return Scaffold(
      backgroundColor: const Color(0xFF8CCB74),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(16, 15, 1808, 822), above: 255, below: 120, belowShare: .4);
        final k = _scale = math.min(f.sx, f.sy);
        Widget at(double l, double t, double r, double b, Widget child, {Key? key}) =>
            Positioned.fromRect(key: key, rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget fit(Widget child, [Alignment to = Alignment.center]) =>
            Align(alignment: to, child: FittedBox(fit: BoxFit.scaleDown, child: child));
        Widget goods(ProductDefinition p) => FittedBox(child: AisleProduct(p, size: 150));
        TextStyle ink(double size) => pictureType(size * k, color: _ink);
        Widget count(int v, String what, double l, double r) => at(
            l, 52, r, 100,
            Semantics(label: '$v $what', excludeSemantics: true, child: fit(Text('$v', style: ink(39)))));

        // Up to three lie as in the picture; more move closer together.
        final rowPitch = math.min(106.0, 352 / need);
        final platePitch = math.min(146.0, 500 / math.max(need, onPlate.length));
        final plateSize = math.min(158.0, platePitch * 1.25);

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),

          // ---------------- CUSTOMER, behind the button
          at(
            // Milo's picture ends at the button, so he stands a little lower.
            switch (customer.characterId) { 'milo' => 1326, 'poppy' => 1320, 'ollie' || 'coco' => 1330, _ => 1382 },
            switch (customer.characterId) { 'milo' => 260, 'poppy' => 268, _ => 292 },
            const {'ollie', 'coco'}.contains(customer.characterId) ? 1660 : 1634,
            customer.characterId == 'milo' ? 657 : 648,
            Shopper(characterId: customer.characterId, variant: customer.variant, happy: done),
          ),

          // ---------------- TOP BAR
          at(62, 22, 168, 127, PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: widget.onHome)),
          at(298, 46, 612, 108,
              fit(Text((widget.title ?? 'Weighing Scale').replaceFirst('  (', '\n('), textAlign: TextAlign.center, style: ink(39)))),
          at(1148, 19, 1260, 128, PictureButton(asset: '$_dir/help.webp', label: 'Help me', onTap: c.weighHelp)),
          count(progress.coins, 'coins', 1362, 1440),
          count(progress.stars, 'stars', 1554, 1628),

          // ---------------- WHAT TO WEIGH
          at(160, 162, kinds.length > 1 ? 400 : 620, 214, fit(Text(done ? 'All done!' : 'Weigh these:', style: ink(38)), Alignment.centerLeft)),
          if (kinds.length > 1)
            for (final (i, id) in kinds.indexed)
              at(
                632 - (kinds.length - i) * 66, 156, 632 - (kinds.length - i) * 66 + 62, 218,
                key: ValueKey('kind_$id'),
                _Kind(
                  product: s.catalog[id],
                  ring: const [Color(0xFFE8B04A), Color(0xFF7FB2CF), Color(0xFFD673C0)][i % 3],
                  selected: id == current,
                  done: w8.weighed.containsKey(id),
                  onTap: () {
                    if (w8.onScale.isNotEmpty && id != current) {
                      GentleHint.show(context, 'Weigh one kind of fruit or vegetable at a time.', ref: ref);
                    }
                    setState(() => _picked = id);
                  },
                ),
              ),
          for (var i = 0; i < need; i++)
            at(
              206 + i * rowPitch - 49, 218, 206 + i * rowPitch + 49, 316,
              AnimatedOpacity(
                opacity: i >= need - placed ? .25 : 1,
                duration: const Duration(milliseconds: 200),
                child: weighed != null || i >= need - placed
                    ? goods(product)
                    : Semantics(
                        button: true,
                        label: 'Weigh ${product.name}',
                        excludeSemantics: true,
                        child: Draggable<String>(
                          data: current,
                          dragAnchorStrategy: pointerDragAnchorStrategy,
                          feedback: FractionalTranslation(
                              translation: const Offset(-.5, -.5), child: AisleProduct(product, size: 140 * k)),
                          childWhenDragging: Opacity(opacity: .3, child: goods(product)),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => _place(current, d.globalPosition),
                            child: goods(product),
                          ),
                        ),
                      ),
              ),
            ),
          at(
            516, 226, 622, 308,
            weighed == null
                ? fit(Text('× $need', style: ink(62)))
                : _Label(junior ? 'Done!' : _kg(weighed), key: ValueKey('label_$current')),
          ),

          // ---------------- CRATE of the same produce
          for (final x in [240.0, 344.0, 448.0]) at(x - 48, 468, x + 48, 564, goods(product)),
          at(280, 374, 446, 524, image('sign')),
          at(322, 397, 404, 473, goods(product)),
          for (final x in [235.0, 330.0, 432.0]) at(x - 53, 484, x + 53, 590, goods(product)),
          at(
            160, 520, 528, 692,
            Semantics(
              label: 'Crate of ${product.nameFor(2).toLowerCase()}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _place(current, d.globalPosition),
                child: image('crate'),
              ),
            ),
          ),

          // ---------------- SCALE
          at(
            660, 186, 1266, 548,
            DragTarget<String>(
              onAcceptWithDetails: (d) => _place(d.data, null),
              builder: (_, cand, _) => AnimatedOpacity(
                opacity: cand.isEmpty ? 0 : 1,
                duration: const Duration(milliseconds: 150),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(center: Alignment(0, -.2), radius: .8, colors: [Color(0x99FFF25A), Color(0x00FFF25A)]),
                  ),
                ),
              ),
            ),
          ),
          at(760, 220, 1200, 350, IgnorePointer(key: _plateKey, child: const SizedBox.expand())),
          for (final (i, id) in onPlate.indexed)
            at(
              979 + (i - (onPlate.length - 1) / 2) * platePitch - plateSize / 2, 354 - plateSize,
              979 + (i - (onPlate.length - 1) / 2) * platePitch + plateSize / 2, 354,
              Semantics(
                button: true,
                label: 'Take off ${s.catalog[id].name}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => c.takeOffScale(id),
                  child: goods(s.catalog[id]),
                ),
              ),
            ),
          at(
            800, 446, 1126, 528,
            TweenAnimationBuilder<double>(
              tween: Tween(end: s.scale.currentGrams(w8).toDouble()),
              duration: const Duration(milliseconds: 600),
              // Younger children count pieces instead of reading weights.
              builder: (_, g, _) => fit(Text(junior ? '$placed / $need' : _kg(g),
                  style: pictureType(66 * k, color: const Color(0xFF6BFF1E), weight: 500))),
            ),
          ),
          at(765, 549, 1161, 667,
              Breathe(on: ready, child: PictureButton(asset: '$_dir/weigh.webp', label: 'Weigh', sound: Sfx.scale, onTap: _weigh))),
          at(
            600, 716, 1310, 787,
            Center(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: const Color(0xFF5A1BA8),
                  shape: StadiumBorder(side: BorderSide(color: Colors.white, width: 4.5 * k)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32 * k, vertical: 12 * k),
                  child: FittedBox(
                      fit: BoxFit.scaleDown, child: Text.rich(TextSpan(style: pictureType(40 * k, color: Colors.white), children: [
                        for (final (i, words) in tip().split('*').indexed)
                          TextSpan(text: words, style: i.isOdd ? const TextStyle(color: Color(0xFFFFF01F)) : null),
                      ]))),
                ),
              ),
            ),
          ),

          // ---------------- NEXT, glowing once everything has a label
          at(
            1354, 660, 1689, 778,
            Breathe(
              on: done,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  shadows: [
                    if (done) ...[
                      BoxShadow(color: const Color(0xFFFFD400), blurRadius: 14 * k, spreadRadius: 14 * k),
                      BoxShadow(color: const Color(0xFFFFF7A0), spreadRadius: 9 * k),
                    ] else ...[
                      BoxShadow(color: const Color(0xFFA6CDF3), spreadRadius: 5.5 * k, offset: Offset(0, 3 * k)),
                      BoxShadow(color: Colors.white, spreadRadius: 5 * k),
                    ],
                  ],
                ),
                child: PictureButton(asset: '$_dir/next.webp', label: 'Next', onTap: _next),
              ),
            ),
          ),

          // ---------------- A HAND TO SHOW THE WAY
          if (done)
            at(1610, 700, 1720, 810, IgnorePointer(child: FittedBox(child: TutorialHand(size: 110 * k))))
          else if (ready)
            at(1080, 590, 1190, 700, IgnorePointer(child: FittedBox(child: TutorialHand(size: 110 * k))))
          else if (w8.onScale.isEmpty && w8.weighed.isEmpty)
            Positioned.fromRect(
              rect: f.rect(const Rect.fromLTWH(200, 270, 110, 110)),
              child: IgnorePointer(child: TutorialHand(size: 110 * k, drag: Offset(700 * f.sx, 10 * f.sy))),
            ),
        ]);
      }),
    );
  }
}

/// A small round button for one kind of produce, ticked off once weighed.
class _Kind extends StatelessWidget {
  const _Kind({required this.product, required this.ring, required this.selected, required this.done, required this.onTap});
  final ProductDefinition product;
  final Color ring;
  final bool selected, done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${product.nameFor(2)}${done ? ', weighed' : ''}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, b) => DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? const Color(0xFFBDEFA0) : (selected ? const Color(0xFFFFDD75) : Colors.white),
                border: Border.all(
                    color: done ? const Color(0xFF2E9E1F) : (selected ? const Color(0xFFFF9A00) : ring),
                    width: b.maxWidth * .06),
              ),
              child: Center(child: AisleProduct(product, size: b.biggest.shortestSide * .7)),
            ),
          ),
        ),
      );
}

/// The sticker the scale prints, popping in where the amount was.
class _Label extends StatelessWidget {
  const _Label(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.scale(scale: .4 + .6 * t, child: child),
        child: FittedBox(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE24D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE07B00), width: 3),
            ),
            child: Text(text, style: pictureType(28, color: _ink)),
          ),
        ),
      );
}
