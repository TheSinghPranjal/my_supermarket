import 'dart:async';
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
  final _scannerKey = GlobalKey();
  Timer? _auto;
  String _display = '0';
  double _scale = 1;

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
    _auto?.cancel();
    _flash.dispose();
    super.dispose();
  }

  void _scan(CheckoutUnit unit, {Offset? from}) {
    final product = c.product(unit.productId);
    void doScan() {
      if (!mounted) return;
      final outcome = c.scanUnit(unit.unitId);
      final audio = ref.read(audioProvider);
      switch (outcome) {
        case ScanOutcome.scanned:
          audio.play(Sfx.beep);
          audio.bump();
          _flash.forward(from: 0);
          setState(() {
            _display = '${product.priceValue}';
          });
          if (c.run?.checkout?.allScanned ?? false) {
            audio.play(Sfx.receipt);
            GentleHint.show(context, 'All scanned! Time to pay.', color: Palette.mint, ref: ref);
          }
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
    }

    if (from != null) {
      final size = 120 * _scale;
      FlyingProduct.fly(context, product, from, FlyingProduct.centerOf(_scannerKey),
          size: size, picture: AisleProduct(product, size: size), onLand: doScan);
    } else {
      doScan();
    }
  }

  void _autoScan() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(milliseconds: 520), (t) {
      final next = c.nextUnscanned();
      if (next == null || !mounted) {
        t.cancel();
        return;
      }
      final unit = c.run!.checkout!.units.firstWhere((u) => u.unitId == next);
      _scan(unit);
    });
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
    final done = pending.isEmpty;
    final customer = s.customers[customerId];

    return Scaffold(
      backgroundColor: const Color(0xFF2FA9F2),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(20, 13, 1804, 819), above: 255, below: 120, belowShare: .4);
        final k = _scale = math.min(f.sx, f.sy);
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
              customer.characterId == 'ollie' ? 104 : 126, 270, customer.characterId == 'ollie' ? 414 : 396, 519,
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
              onAcceptWithDetails: (d) => _scan(d.data),
              builder: (_, cand, _) => AnimatedBuilder(
                key: _scannerKey,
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
          at(398, 330, 806, 540, _Belt(
            // Once everything is scanned it all stands there again, ready to pay for.
            pending: done ? checkout.units : pending,
            scanned: done,
            total: checkout.units.length,
            onTap: (unit, from) => _scan(unit, from: from),
          )),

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
          if (!done && (junior || progress.settings.autoCheckoutHelper))
            at(778, 641, 1214, 780, PictureButton(asset: '$_dir/auto.webp', label: 'Auto-scan', onTap: _autoScan)),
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
          else if (checkout.scannedItems.isEmpty)
            Positioned.fromRect(
              rect: f.rect(const Rect.fromLTWH(455, 430, 110, 110)),
              child: IgnorePointer(child: TutorialHand(size: 110 * k, drag: Offset(390 * f.sx, 0))),
            ),
        ]);
      }),
    );
  }
}

/// The shopping that still has to be scanned, as large as fits on the belt.
class _Belt extends StatelessWidget {
  const _Belt({required this.pending, required this.total, required this.onTap, this.scanned = false});

  /// Only to look at: nothing here can be scanned again.
  final bool scanned;

  /// How many there were at the start: this sets the size, so that nothing
  /// grows when an item leaves the belt.
  final int total;
  final List<CheckoutUnit> pending;
  final void Function(CheckoutUnit unit, Offset from) onTap;

  @override
  Widget build(BuildContext context) => Consumer(builder: (context, ref, _) {
        final catalog = ref.watch(gameServicesProvider).catalog;
        return LayoutBuilder(builder: (context, b) {
          // Two stand like in the picture; from five on, the belt scrolls.
          final size = math.min(b.maxHeight * .86, b.maxWidth / total.clamp(2, 4) * .92);
          return Align(
            alignment: Alignment.bottomLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: pending.length > 4 ? null : const NeverScrollableScrollPhysics(),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final unit in pending)
                  Padding(
                    key: ValueKey('${unit.unitId}$scanned'),
                    padding: EdgeInsets.symmetric(horizontal: size * .04),
                    child: scanned
                        ? _PopIn(child: _BeltGoods(product: catalog[unit.productId], size: size))
                        : _BeltItem(product: catalog[unit.productId], size: size, unit: unit, onTap: (from) => onTap(unit, from)),
                  ),
              ]),
            ),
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

class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.scale(scale: t, alignment: Alignment.bottomCenter, child: child),
        child: child,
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
  final void Function(Offset from) onTap;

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
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTapUp: (d) => onTap(d.globalPosition), child: art),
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
