import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/presentation/shopper.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../shopping/presentation/aisle_art.dart' show AisleProduct;
import '../../shopping/presentation/shopping_list_panel.dart' show Stitches;
import '../../weighing/domain/weighing.dart';
import '../domain/checkout.dart';

/// Artwork cut by tools/build_scan_art.py; rects below are in pixels of the
/// original picture (assets/source/scan.png).
const _dir = 'assets/images/scan';
const _ink = Color(0xFF3B0A63);

/// Simple drawn barcode (bars only, no long numbers).
class BarcodeStripe extends StatelessWidget {
  const BarcodeStripe(this.code, {super.key, this.width = 70, this.height = 22});
  final String code;
  final double width, height;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(width, height), painter: _BarcodePainter(code));
}

class _BarcodePainter extends CustomPainter {
  _BarcodePainter(this.code);
  final String code;
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(3)), Paint()..color = Palette.white);
    final digits = code.codeUnits;
    var x = 3.0;
    final unit = (s.width - 6) / (digits.length * 4);
    for (final d in digits) {
      final wBar = unit * (1 + d % 3);
      c.drawRect(Rect.fromLTWH(x, 2, wBar * .8, s.height - 4), Paint()..color = Palette.graphite);
      x += wBar + unit * (1 + (d ~/ 3) % 2);
      if (x > s.width - 3) break;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.code != code;
}

/// The scanning counter: the customer's shopping waits on the belt, and every
/// item goes over the scanner onto the receipt.
class CheckoutScene extends ConsumerStatefulWidget {
  const CheckoutScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<CheckoutScene> createState() => _CheckoutSceneState();
}

class _CheckoutSceneState extends ConsumerState<CheckoutScene> with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final _belt = GlobalKey<_BeltState>();

  /// Something is still rolling past the scanner.
  bool _rolling = false;
  String _display = '0';

  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in ['scene', 'tutu', 'thumb', 'auto', 'pay', 'home']) {
      precacheImage(AssetImage('$_dir/$n.webp'), context);
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  /// Called as an item passes under the light. False sends it back.
  bool _scan(CheckoutUnit unit) {
    final product = c.product(unit.productId);
    final outcome = c.scanUnit(unit.unitId);
    final audio = ref.read(audioProvider);
    switch (outcome) {
      case ScanOutcome.scanned:
        audio.play(Sfx.beep);
        audio.bump();
        _flash.forward(from: 0);
        setState(() => _display = '${product.priceValue}');
        return true;
      case ScanOutcome.duplicate:
        audio.play(Sfx.scanError);
        GentleHint.show(context, 'Already scanned! We never charge twice.', ref: ref);
      case ScanOutcome.needsWeighing:
        audio.play(Sfx.scanError);
        GentleHint.show(context, 'Weigh the ${product.nameFor(2).toLowerCase()} first!', ref: ref);
      case ScanOutcome.invalid:
      case ScanOutcome.wrongProduct:
        audio.play(Sfx.scanError);
    }
    return false;
  }

  void _onRolling(bool rolling) {
    if (!mounted) return;
    setState(() => _rolling = rolling);
    if (!rolling && (c.run?.checkout?.allScanned ?? false)) {
      ref.read(audioProvider).play(Sfx.receipt);
      GentleHint.show(context, 'All scanned! Time to pay.', color: Palette.mint, ref: ref);
    }
  }

  void _takePayment() {
    if (!c.finishScanning()) {
      GentleHint.show(context, 'Scan every item on the belt first!', ref: ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkout = ref.watch(gameControllerProvider.select((g) => g.run?.checkout));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final customerId = ref.watch(gameControllerProvider.select((g) => g.run?.session?.customerId ?? 'milo'));
    final s = ref.watch(gameServicesProvider);
    if (checkout == null) return const SizedBox.shrink();
    final junior = progress.isJunior;
    final receipt = checkout.receipt(s.catalog);
    final total = checkout.subtotal(s.catalog);
    final pending = checkout.unscanned;
    // Ready to pay once the last item has left the belt.
    final done = pending.isEmpty && !_rolling;
    final customer = s.customers[customerId];

    return Scaffold(
      backgroundColor: const Color(0xFF2FA9F2),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(20, 13, 1804, 819), above: 255, below: 120, belowShare: .4);
        final k = math.min(f.sx, f.sy);
        Widget at(double l, double t, double r, double b, Widget child) =>
            Positioned.fromRect(rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget fit(Widget child, [Alignment to = Alignment.center]) =>
            Align(alignment: to, child: FittedBox(fit: BoxFit.scaleDown, child: child));
        TextStyle ink(double size) => pictureType(size * k, color: _ink);
        Widget count(int v, String what, double l, double r) => at(
            l, 46, r, 94,
            Semantics(label: '$v $what', excludeSemantics: true, child: fit(Text('$v', style: ink(37)))));

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),

          // ---------------- TOP BAR
          at(65, 25, 172, 131, PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: widget.onHome)),
          at(302, 46, 592, 104,
              fit(Text((widget.title ?? 'Checkout').replaceFirst('  (', '\n('), textAlign: TextAlign.center, style: ink(39)))),
          count(progress.coins, 'coins', 1304, 1366),
          count(progress.stars, 'stars', 1504, 1566),

          // ---------------- CUSTOMER, behind the counter
          at(
            158, 160, 476, 244,
            fit(Text(done ? 'How much is it?' : 'Beep beep! Scan my\nthings, please!',
                textAlign: TextAlign.center, style: ink(36).copyWith(height: 1.14))),
          ),
          if (customer.characterId == 'tutu')
            at(112, 266, 398, 550, image('tutu'))
          else if (customer.characterId == 'kiki')
            at(166, 284, 386, 550, const Shopper(characterId: 'kiki', counter: true))
          else
            at(
              const {'ollie', 'coco'}.contains(customer.characterId) ? 104 : 126, 270, const {'ollie', 'coco'}.contains(customer.characterId) ? 414 : 396, 519,
              ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: 330 * f.sy,
                  child: Shopper(
                      characterId: customer.characterId, variant: customer.variant, happy: checkout.scannedItems.isNotEmpty, counter: true),
                ),
              ),
            ),

          // ---------------- THE CASHIER'S THUMB
          at(996, 280, 1068, 370, WavingHand(pivot: const Alignment(.55, .45), angle: .13, child: image('thumb'))),

          // ---------------- SCANNER
          at(
            772, 340, 990, 560,
            DragTarget<CheckoutUnit>(
              onAcceptWithDetails: (d) => _belt.currentState?.drop(d.data),
              builder: (_, cand, _) => AnimatedBuilder(
                animation: _flash,
                builder: (_, _) {
                  final glow = _flash.isAnimating ? 1 - _flash.value : (cand.isNotEmpty ? .6 : 0.0);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(radius: .62, colors: [
                        const Color(0xFFFF5040).withValues(alpha: .85 * glow),
                        const Color(0xFFFF2A2A).withValues(alpha: 0),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
          at(1238, 351, 1314, 391,
              fit(Text(done ? '$total' : _display, style: pictureType(36 * k, color: const Color(0xFF2FE22B))), Alignment.centerRight)),

          // ---------------- BELT
          at(
            _Belt.left, 330, _Belt.right, 540,
            _Belt(key: _belt, pending: pending, total: checkout.units.length, onScan: _scan, onRolling: _onRolling),
          ),

          // ---------------- RECEIPT
          at(1372, 244, 1716, 480, _ReceiptRows(lines: receipt, junior: junior, scale: k)),
          at(1652, 498, 1710, 548, fit(Text('$total', style: ink(43)), Alignment.centerRight)),

          // ---------------- BUTTONS
          at(
            318, 672, 660, 756,
            Semantics(
              label: done ? 'Everything is scanned! Take the payment.' : 'Drag or tap each item across the scanner.',
              excludeSemantics: true,
              child: fit(
                Text.rich(
                  TextSpan(
                    style: pictureType(33 * k, color: Colors.white, shadows: [
                      Shadow(color: const Color(0xFF21004F), offset: Offset(0, 1.6 * k), blurRadius: 2 * k),
                    ]).copyWith(height: 1.18),
                    children: [
                      TextSpan(text: done ? 'Everything is scanned!\n' : 'Drag or tap each item\n'),
                      TextSpan(text: done ? 'Take the payment.' : 'across the scanner.', style: const TextStyle(color: Color(0xFFFFF02E))),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          if (pending.isNotEmpty && (junior || progress.settings.autoCheckoutHelper))
            at(778, 641, 1214, 780, PictureButton(asset: '$_dir/auto.webp', label: 'Auto-scan', onTap: () => _belt.currentState?.rollAll())),
          at(
            1239, 641, 1702, 780,
            Breathe(
              on: done,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  shadows: [
                    if (done) ...[
                      BoxShadow(color: const Color(0xFFFFD400), blurRadius: 14 * k, spreadRadius: 13 * k),
                      BoxShadow(color: const Color(0xFFFFF36B), spreadRadius: 8 * k),
                    ],
                  ],
                ),
                child: PictureButton(asset: '$_dir/pay.webp', label: 'Take payment', sound: done ? Sfx.register : Sfx.pop, onTap: _takePayment),
              ),
            ),
          ),
          if (done) ...[
            at(1684, 600, 1756, 676, const CustomPaint(painter: _Rays())),
            at(1610, 716, 1720, 826, IgnorePointer(child: FittedBox(child: TutorialHand(size: 110 * k)))),
          ]
          else if (checkout.scannedItems.isEmpty && !_rolling)
            // From the item next to the scanner into the light.
            Positioned.fromRect(
              rect: f.rect(Rect.fromLTWH(_Belt.front - _Belt.slotFor(checkout.units.length) / 2 - 35, 430, 110, 110)),
              child: IgnorePointer(
                child: TutorialHand(
                    size: 110 * k,
                    drag: Offset((_Belt.light - _Belt.front + _Belt.slotFor(checkout.units.length) / 2) * f.sx, 0)),
              ),
            ),
        ]);
      }),
    );
  }
}

/// The moving belt. The shopping waits in a queue whose front stands next to
/// the scanner, on the right. A scanned item rolls on through the light and off
/// the end, and everything behind it rolls along to close the gap.
class _Belt extends StatefulWidget {
  const _Belt({super.key, required this.pending, required this.total, required this.onScan, required this.onRolling});

  // All in pixels of the picture.
  static const left = 372.0, right = 1085.0;

  /// Where the queue ends, the middle of the light, and rolling speed a second.
  static const front = 800.0, light = 880.0, speed = 270.0;

  /// Room for one item. It depends on how many there were at the start, so
  /// that nothing grows when an item leaves; four fit, others roll in later.
  static double slotFor(int total) => math.min(194, 405 / total.clamp(2, 4));

  final List<CheckoutUnit> pending;
  final int total;
  final bool Function(CheckoutUnit unit) onScan;
  final ValueChanged<bool> onRolling;

  @override
  State<_Belt> createState() => _BeltState();
}

class _BeltState extends State<_Belt> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// Left side of every item, and how far one is lifted to pass the others.
  final _x = <String, double>{};
  final _lift = <String, double>{};

  /// On the way through the scanner and off the belt.
  final _riding = <String, CheckoutUnit>{};
  final _scanned = <String>{};
  bool _all = false;

  double get _slot => _Belt.slotFor(widget.total);
  List<CheckoutUnit> get _waiting => [
        for (final u in widget.pending)
          if (!_riding.containsKey(u.unitId)) u,
      ];
  double _place(int i) => _Belt.front - (i + 1) * _slot;

  @override
  void didUpdateWidget(_Belt old) {
    super.didUpdateWidget(old);
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void ride(CheckoutUnit unit) {
    if (_riding.containsKey(unit.unitId) || !widget.pending.any((u) => u.unitId == unit.unitId)) return;
    final first = _riding.isEmpty;
    setState(() => _riding[unit.unitId] = unit);
    if (first) widget.onRolling(true);
    _run();
  }

  /// Dropped into the light by hand: it rolls on from there.
  void drop(CheckoutUnit unit) {
    if (_riding.containsKey(unit.unitId)) return;
    _x[unit.unitId] = _Belt.light - _slot / 2;
    ride(unit);
  }

  /// One after the other, front of the queue first.
  void rollAll() {
    _all = true;
    _run();
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .5);
    _last = now;
    final step = _Belt.speed * dt;
    var moving = false;

    final waiting = _waiting;
    for (final (i, u) in waiting.indexed) {
      final to = _place(i), from = _x[u.unitId] ?? to;
      _x[u.unitId] = from < to ? math.min(from + step, to) : math.max(from - step * 3, to);
      if (_x[u.unitId] != to) moving = true;
    }
    for (final u in _riding.values.toList()) {
      final id = u.unitId;
      final x = _x[id] = _x[id]! + step;
      final passing = !_scanned.contains(id) && waiting.any((w) => (_x[w.unitId]! - x).abs() < _slot * .9 && _x[w.unitId]! > x);
      final lift = _lift[id] ?? 0;
      _lift[id] = passing ? math.min(lift + dt * 6, 1) : math.max(lift - dt * 6, 0);
      if (x + _slot / 2 >= _Belt.light && !_scanned.contains(id)) {
        if (widget.onScan(u)) {
          _scanned.add(id);
        } else {
          _riding.remove(id);
          _all = false;
        }
      }
      if (x >= _Belt.right) _riding.remove(id);
      if (_riding.isEmpty) {
        // With more to come the belt simply keeps rolling.
        if (!_all || _waiting.isEmpty) widget.onRolling(false);
      }
    }
    if (_all && !moving) {
      final next = _waiting.firstOrNull;
      next == null ? _all = false : ride(next);
    }
    if (!moving && _riding.isEmpty && !_all) _ticker.stop();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Consumer(builder: (context, ref, _) {
        final catalog = ref.watch(gameServicesProvider).catalog;
        return LayoutBuilder(builder: (context, b) {
          final u = b.maxWidth / (_Belt.right - _Belt.left);
          final size = math.min(b.maxHeight * .86, _slot * u * .925);
          Widget stand(CheckoutUnit unit, double x, Widget child) {
            // Fades in at the far left, and out where the belt ends.
            final alpha = math.min((x - _place(4)) / _slot, (_Belt.right - x - _slot * .25) / 70).clamp(0.0, 1.0);
            return Positioned(
              key: ValueKey(unit.unitId),
              left: (x - _Belt.left) * u + (_slot * u - size) / 2,
              bottom: Curves.easeInOut.transform(_lift[unit.unitId] ?? 0) * size * .4,
              child: IgnorePointer(ignoring: alpha < .5, child: Opacity(opacity: alpha, child: child)),
            );
          }

          return ClipRect(
            child: Stack(children: [
              for (final (i, unit) in _waiting.indexed)
                stand(unit, _x[unit.unitId] ??= _place(i),
                    _BeltItem(product: catalog[unit.productId], size: size, unit: unit, onTap: () => ride(unit))),
              for (final unit in _riding.values)
                stand(unit, _x[unit.unitId]!, _BeltGoods(product: catalog[unit.productId], size: size)),
            ]),
          );
        });
      });
}

/// A product with its barcode sticker.
class _BeltGoods extends StatelessWidget {
  const _BeltGoods({required this.product, required this.size});
  final ProductDefinition product;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        AisleProduct(product, size: size),
        Container(
          margin: EdgeInsets.only(bottom: size * .05),
          padding: EdgeInsets.symmetric(horizontal: size * .05, vertical: size * .03),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(size * .08),
            border: Border.all(color: const Color(0xFF5B4A9C), width: size * .013),
          ),
          child: BarcodeStripe(product.barcodeId, width: size * .38, height: size * .14),
        ),
      ]),
    );
}

/// Three little rays beside the button that is ready to press.
class _Rays extends CustomPainter {
  const _Rays();
  @override
  void paint(Canvas canvas, Size size) {
    final from = Offset(-size.width * .25, size.height * 1.2);
    for (final (angle, near, far) in [(-1.32, .72, 1.2), (-.86, .82, 1.4), (-.42, .8, 1.2)]) {
      final d = Offset.fromDirection(angle, size.height);
      for (final (color, width) in [(Colors.white, .3), (const Color(0xFFFF9D00), .19), (const Color(0xFFFFD21C), .13)]) {
        canvas.drawLine(from + d * near, from + d * far,
            Paint()..color = color..strokeWidth = size.height * width..strokeCap = StrokeCap.round);
      }
    }
  }

  @override
  bool shouldRepaint(_Rays old) => false;
}

class _BeltItem extends StatelessWidget {
  const _BeltItem({required this.product, required this.size, required this.onTap, required this.unit});
  final ProductDefinition product;
  final double size;
  final CheckoutUnit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = _BeltGoods(product: product, size: size);
    return Semantics(
      button: true,
      label: 'Scan ${product.name}',
      excludeSemantics: true,
      child: Draggable<CheckoutUnit>(
        data: unit,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: FractionalTranslation(translation: const Offset(-.5, -.5), child: AisleProduct(product, size: size * 1.05)),
        childWhenDragging: Opacity(opacity: .3, child: art),
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: art),
      ),
    );
  }
}

/// Picture, name, how many and price of everything scanned so far.
class _ReceiptRows extends ConsumerWidget {
  const _ReceiptRows({required this.lines, required this.junior, required this.scale});
  final List<ReceiptLine> lines;
  final bool junior;
  final double scale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(gameServicesProvider).catalog;
    return LayoutBuilder(builder: (context, b) {
      final h = (b.maxHeight / math.max(lines.length, 1)).clamp(38 * scale, 83 * scale);
      final text = math.min(h * .44, 33 * scale);
      Widget fit(String t, Alignment to) => Align(
          alignment: to,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: pictureType(text, color: const Color(0xFF4A0F3C)))));
      final rows = [
        for (final line in lines)
          SizedBox(
            height: h,
            child: Stack(children: [
              Row(children: [
                SizedBox(width: 6 * scale),
                AisleProduct(catalog[line.productId], size: math.min(h * .86, 62 * scale)),
                SizedBox(width: 10 * scale),
                Expanded(
                  flex: 10,
                  child: fit(
                      '${catalog[line.productId].nameFor(line.quantity)}'
                      '${line.grams != null && !junior ? ' ${ProduceScaleService.format(line.grams!)}' : ''}',
                      Alignment.centerLeft),
                ),
                SizedBox(width: 6 * scale),
                Expanded(flex: 5, child: fit('× ${line.quantity}', Alignment.center)),
                Expanded(flex: 4, child: fit('${line.lineTotal}', Alignment.centerRight)),
                SizedBox(width: 10 * scale),
              ]),
              Positioned(left: 4 * scale, right: 4 * scale, bottom: 1, height: 0, child: CustomPaint(painter: Stitches(scale))),
            ]),
          ),
      ];
      // A long receipt keeps its newest line in sight.
      final long = lines.length * h > b.maxHeight + 1;
      return ListView(padding: EdgeInsets.zero, reverse: long, children: long ? rows.reversed.toList() : rows);
    });
  }
}
