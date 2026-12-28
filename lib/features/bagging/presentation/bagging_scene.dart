import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../checkout/domain/checkout.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../shopping/presentation/aisle_art.dart' show AisleProduct, BrightArt;
import '../domain/bagging.dart';

/// Artwork cut by tools/build_bag_art.py; rects below are in pixels of the
/// original picture (assets/source/bag.png).
const _dir = 'assets/images/bag';
const _ink = Color(0xFF2D0A5E);
const _glow = Color(0xFFFFE600);

String _bagFile(BagGroup g) => g == BagGroup.home ? 'home_more' : g.name;

/// The packing counter: the shopping waits on the tray, and every item goes
/// into the bag it belongs in.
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in [
      'scene', 'panda', 'home', 'help', 'mybag', //
      for (final g in BagGroup.values) ...[_bagFile(g), '${_bagFile(g)}_front'],
    ]) {
      precacheImage(AssetImage('$_dir/$n.webp'), context);
    }
  }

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

  void _handOver() {
    if (!c.handOverBags()) GentleHint.show(context, 'Pack every item first!', ref: ref);
  }

  /// Heavy things first and soft ones last, so the guide is never refused.
  CheckoutUnit _next(List<CheckoutUnit> units) {
    int weight(CheckoutUnit u) {
      final p = c.product(u.productId);
      return p.heavy ? 0 : (p.fragile ? 2 : 1);
    }

    return units.reduce((a, b) => weight(b) < weight(a) ? b : a);
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    final b = run?.bagging;
    if (run == null || b == null) return const SizedBox.shrink();
    final customer = s.customers[run.session?.customerId ?? 'milo'];
    final junior = progress.isJunior;
    final waiting = b.unpacked;
    final done = b.allBagged;
    // Younger children are always shown where to go, others only at the start.
    final guided = waiting.isNotEmpty && (junior || waiting.length == b.units.length) ? _next(waiting) : null;
    final target = guided == null ? null : s.bagging.suggestBag(b, guided.unitId);

    return Scaffold(
      backgroundColor: const Color(0xFF2FA9F2),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(16, 18, 1807, 817), above: 255, below: 120, belowShare: .4);
        final k = math.min(f.sx, f.sy);
        Widget at(double l, double t, double r, double b, Widget child, {Key? key}) =>
            Positioned.fromRect(key: key, rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget fit(Widget child) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: child));
        TextStyle ink(double size) => pictureType(size * k, color: _ink);
        Widget count(int v, String what, double l, double r) => at(
            l, 50, r, 92,
            Semantics(label: '$v $what', excludeSemantics: true, child: fit(Text('$v', style: ink(35)))));

        // Three bags stand where the picture has them; more squeeze closer.
        final n = b.bags.length;
        final gap = n == 1 ? 0.0 : math.min(423.0, 1236 / n);
        final z = math.min(1.0, (n < 3 ? 423 : gap) / 392);
        double bagX(int i) => 784 + (i - (n - 1) / 2) * gap;

        // Cards keep the picture's size up to five, then shrink to stay in the tray.
        const trayL = 200.0, trayR = 1550.0;
        final m = waiting.length;
        final pitch = m == 0 ? 0.0 : math.min(247.0, (trayR - trayL) / m);
        final cardW = math.max(math.min(194.0, pitch - 8), 66.0);
        double cardX(int i) => (trayL + trayR) / 2 + (i - (m - 1) / 2) * pitch;

        final from = guided == null ? -1 : waiting.indexOf(guided);
        final to = b.bags.indexWhere((g) => g.bagId == target);

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),

          // ---------------- CUSTOMER, behind the button
          if (customer.characterId == 'milo')
            at(1424, 330, 1688, 641, image('panda'))
          else
            at(
              1440, 345, 1690, 641,
              customer.characterId == 'bella'
                  ? Image.asset('assets/images/briefing/bella.webp',
                      alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium)
                  : FittedBox(
                      alignment: Alignment.bottomCenter,
                      child: BrightArt(
                        child: CustomerAvatar(
                            characterId: customer.characterId,
                            variant: customer.variant,
                            pose: done ? CustomerPose.thankful : CustomerPose.waiting,
                            height: 300),
                      ),
                    ),
            ),

          // ---------------- TOP BAR
          at(62, 24, 163, 125, PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: widget.onHome)),
          at(278, 44, 650, 102,
              fit(Text((widget.title ?? 'Pack the Bags').replaceFirst('  (', '\n('), textAlign: TextAlign.center, style: ink(37)))),
          at(1280, 20, 1386, 124, PictureButton(asset: '$_dir/help.webp', label: 'Help me', onTap: c.bagHelp)),
          count(progress.coins, 'coins', 1490, 1558),
          count(progress.stars, 'stars', 1672, 1738),

          // ---------------- BAGS
          for (final (i, bag) in b.bags.indexed)
            at(
              bagX(i) - 200 * z, 768 - 386 * z, bagX(i) + 200 * z, 768 + 14 * z,
              key: ValueKey(bag.bagId),
              DragTarget<CheckoutUnit>(
                onAcceptWithDetails: (d) => _drop(d.data, bag),
                builder: (_, cand, _) => Wiggle(
                  trigger: _wiggle[bag.bagId] ?? 0,
                  child: AnimatedScale(
                    scale: cand.isNotEmpty ? 1.06 : 1,
                    alignment: Alignment.bottomCenter,
                    duration: const Duration(milliseconds: 150),
                    child: _BagView(
                      bag: bag,
                      glow: cand.isNotEmpty || bag.bagId == target,
                      products: [for (final id in bag.products) (id, s.catalog[b.productOf(id)!])],
                      labelled: bag.category == BagGroup.home
                          ? s.catalog.products.where((p) => p.bagGroup == BagGroup.home).take(2).toList()
                          : const [],
                      onTapItem: c.unbag,
                    ),
                  ),
                ),
              ),
            ),

          // ---------------- TRAY
          at(
            512, 148, 1278, 210,
            fit(Text.rich(
              TextSpan(style: ink(48), children: [
                TextSpan(text: done ? 'All packed! ' : 'Drag each item '),
                TextSpan(
                    text: done ? 'Hand over the bags' : 'into the right bag', style: const TextStyle(color: Color(0xFFE6004F))),
              ]),
            )),
          ),
          for (final (i, unit) in waiting.indexed)
            at(
              cardX(i) - cardW / 2, 216, cardX(i) + cardW / 2, 350,
              key: ValueKey(unit.unitId),
              _Card(product: s.catalog[unit.productId], unit: unit, glow: unit == guided, tag: !junior),
            ),
          if (from >= 0 && to >= 0) ...[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _GuideArrow(
                    f.rect(Rect.fromLTWH(cardX(from), 352, 0, 0)).topLeft,
                    f.rect(Rect.fromLTWH(bagX(to), 768 - 288 * z, 0, 0)).topLeft,
                    k,
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: f.rect(Rect.fromLTWH(cardX(from) + 6, 285, 110, 110)),
              child: IgnorePointer(
                child: TutorialHand(size: 110 * k, drag: Offset((bagX(to) - cardX(from)) * f.sx, 170 * f.sy)),
              ),
            ),
          ],

          // ---------------- HAND OVER
          at(1422, 638, 1784, 778, _Pulse(on: done, child: _HandOver(done: done, packed: b.units.length - m, total: b.units.length, scale: k, onTap: _handOver))),
          if (done) at(1690, 690, 1800, 800, IgnorePointer(child: FittedBox(child: TutorialHand(size: 110 * k)))),
        ]);
      }),
    );
  }
}

/// "My Bag": how much is packed, and the way to hand everything over.
class _HandOver extends StatelessWidget {
  const _HandOver({required this.done, required this.packed, required this.total, required this.scale, required this.onTap});
  final bool done;
  final int packed, total;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        PictureButton(asset: '$_dir/mybag.webp', label: 'Hand over', sound: done ? Sfx.thanks : Sfx.pop, onTap: onTap),
        IgnorePointer(
          child: ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.fromLTRB(144 * scale, 18 * scale, 44 * scale, 26 * scale),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(done ? 'Hand over' : 'My Bag', style: pictureType(42 * scale, color: _ink)),
                  Text('($packed / $total)', style: pictureType(32 * scale, color: const Color(0xFF6A1B7B))),
                ]),
              ),
            ),
          ),
        ),
      ]);
}

/// Breathes gently while [on], to say "press me".
class _Pulse extends StatefulWidget {
  const _Pulse({required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  void _sync() => widget.on ? _c.repeat(reverse: true) : _c.reset();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Pulse old) {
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

/// One item on the tray. Everything inside is sized from the card, so tags
/// and long lists can never spill out of it.
class _Card extends StatelessWidget {
  const _Card({required this.product, required this.unit, required this.glow, required this.tag});
  final ProductDefinition product;
  final CheckoutUnit unit;
  final bool glow, tag;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        final h = b.maxHeight, r = math.min(h * .22, b.maxWidth * .22);
        final note = !tag ? null : (product.heavy ? 'heavy' : (product.fragile ? 'gentle' : null));
        final size = math.min(b.maxWidth * .92, h * (note == null ? .86 : .7));
        final card = DecoratedBox(
          decoration: BoxDecoration(
            color: glow ? const Color(0xFFFFF6D2) : const Color(0xFFFFF7EE),
            borderRadius: BorderRadius.circular(r),
            border: Border.all(color: glow ? const Color(0xFFB08A9A) : const Color(0xFF7C4AD9), width: h * .022),
            boxShadow: [
              if (glow) ...[
                BoxShadow(color: _glow, blurRadius: h * .1, spreadRadius: h * .05),
                BoxShadow(color: Colors.white, spreadRadius: h * .035),
              ],
            ],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AisleProduct(product, size: size),
            if (note != null)
              SizedBox(
                height: h * .2,
                width: b.maxWidth * .86,
                child: FittedBox(
                  child: Text(note,
                      style: pictureType(24, color: product.heavy ? const Color(0xFF8A4B14) : const Color(0xFFE6004F))),
                ),
              ),
          ]),
        );
        return Semantics(
          label: product.name,
          excludeSemantics: true,
          child: Draggable<CheckoutUnit>(
            data: unit,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: FractionalTranslation(translation: const Offset(-.5, -.5), child: AisleProduct(product, size: h)),
            childWhenDragging: Opacity(opacity: .35, child: card),
            child: card,
          ),
        );
      });
}

/// A bag with the shopping peeking out between its back and its front.
/// Everything is placed in the 400 × 400 box the art builder cut.
class _BagView extends StatelessWidget {
  const _BagView({required this.bag, required this.glow, required this.products, required this.labelled, required this.onTapItem});
  final ShoppingBag bag;
  final bool glow;

  /// Unit id and product, bottom of the bag first.
  final List<(String, ProductDefinition)> products;

  /// Two examples for the bag whose label is not in the picture.
  final List<ProductDefinition> labelled;
  final void Function(String unitId) onTapItem;

  @override
  Widget build(BuildContext context) {
    final file = _bagFile(bag.category);
    final top = products.skip(math.max(0, products.length - 4)).toList();
    Widget art(String name) => Positioned.fill(
        child: Image.asset('$_dir/$name.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '${BaggingService.bagTitle(bag.category)} bag, ${bag.products.length} of ${bag.capacity}',
      child: LayoutBuilder(builder: (context, b) {
        final x = b.maxWidth / 400, y = b.maxHeight / 400, k = math.min(x, y);
        Widget at(double l, double t, double w, double h, Widget child) =>
            Positioned(left: l * x, top: t * y, width: w * x, height: h * y, child: child);
        return Stack(clipBehavior: Clip.none, children: [
          if (glow)
            at(
              -20, -50, 440, 300,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: .5,
                    colors: [_glow, _glow.withValues(alpha: .85), _glow.withValues(alpha: 0)],
                    stops: const [0, .55, 1],
                    transform: const _Widen(),
                  ),
                ),
              ),
            ),
          art(file),
          for (final (i, (id, product)) in top.indexed)
            at(
              200 + (i - (top.length - 1) / 2) * (top.length > 3 ? 62 : 78) - 55, 22, 110, 110,
              Semantics(
                button: true,
                label: 'Take out ${product.name}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTapItem(id),
                  child: FittedBox(child: AisleProduct(product, size: 110)),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Stack(children: [
                  art('${file}_front'),
                  if (labelled.isNotEmpty) ...[
                    for (final (i, p) in labelled.indexed) at(122 + i * 84, 142, 76, 76, FittedBox(child: AisleProduct(p, size: 76))),
                    at(
                      100, 218, 205, 70,
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('HOME &\nMORE',
                            textAlign: TextAlign.center, style: pictureType(33 * k, color: _ink, weight: 700)),
                      ),
                    ),
                  ],
                  at(
                    120, 318, 165, 40,
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('${bag.products.length} / ${bag.capacity}', style: pictureType(36 * k, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Stretches a round gradient to the full width of its box.
class _Widen extends GradientTransform {
  const _Widen();
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.center, k = bounds.width / bounds.shortestSide;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(k, 1, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// The dashed arrow from the glowing item to the bag it belongs in.
class _GuideArrow extends CustomPainter {
  const _GuideArrow(this.from, this.to, this.scale);
  final Offset from, to;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(to.dx + (from.dx - to.dx) * .22, from.dy + (to.dy - from.dy) * .2, to.dx, to.dy);
    final line = path.computeMetrics().first;
    final head = 44 * scale, end = math.max(line.length - head * .7, 1.0);
    final dashes = Path();
    for (var d = 0.0; d < end; d += 34 * scale) {
      dashes.addPath(line.extractPath(d, math.min(d + 19 * scale, end)), Offset.zero);
    }
    final tip = line.getTangentForOffset(line.length)!;
    final dir = tip.vector, side = Offset(-dir.dy, dir.dx);
    final base = tip.position - dir * head;
    final arrow = Path()
      ..addPolygon([tip.position, base + side * head * .55, base + dir * head * .22, base - side * head * .55], true);
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const purple = Color(0xFF4A12C4);
    canvas
      ..drawPath(dashes, stroke(Colors.white, 20))
      ..drawPath(arrow, stroke(Colors.white, 16))
      ..drawPath(dashes, stroke(purple, 10))
      ..drawPath(arrow, stroke(purple, 5))
      ..drawPath(arrow, Paint()..color = purple);
  }

  @override
  bool shouldRepaint(_GuideArrow old) => old.from != from || old.to != to || old.scale != scale;
}
