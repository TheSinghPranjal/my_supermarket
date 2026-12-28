import 'dart:async';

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
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';
import '../../weighing/domain/weighing.dart';
import '../domain/checkout.dart';

/// Simple drawn barcode for Explorer mode (bars only, no long numbers).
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

class CheckoutScene extends ConsumerStatefulWidget {
  const CheckoutScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<CheckoutScene> createState() => _CheckoutSceneState();
}

class _CheckoutSceneState extends ConsumerState<CheckoutScene> with TickerProviderStateMixin {
  late final AnimationController _belt = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  late final AnimationController _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final _scannerKey = GlobalKey();
  Timer? _auto;
  String _display = '0';
  CustomerPose _pose = CustomerPose.waiting;

  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void dispose() {
    _auto?.cancel();
    _belt.dispose();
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
            _pose = CustomerPose.happy;
          });
          if (c.run?.checkout?.allScanned ?? false) {
            audio.play(Sfx.receipt);
            setState(() => _pose = CustomerPose.happy);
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
      FlyingProduct.fly(context, product, from, FlyingProduct.centerOf(_scannerKey), size: 90 * context.u, onLand: doScan);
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

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final checkout = ref.watch(gameControllerProvider.select((g) => g.run?.checkout));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final customerId = ref.watch(gameControllerProvider.select((g) => g.run?.session?.customerId ?? 'milo'));
    final s = ref.watch(gameServicesProvider);
    if (checkout == null) return const SizedBox.shrink();
    final look = s.progression.lookFor(progress);
    final junior = progress.isJunior;
    final receipt = checkout.receipt(s.catalog);
    final total = checkout.subtotal(s.catalog);
    final pending = checkout.unscanned;
    final customer = s.customers[customerId];

    return SceneScaffold(
      background: CheckoutScenePainter(look),
      title: widget.title ?? 'Checkout',
      onHome: widget.onHome,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final counterTop = h * .5;
        return Stack(children: [
          // Customer waiting on the left.
          Positioned(
            left: w * .01,
            bottom: h * .36,
            child: Column(children: [
              SpeechBubble(
                child: Text(pending.isEmpty ? 'How much is it?' : 'Beep beep! Scan my things, please.', style: context.ts(28)),
              ),
              CustomerAvatar(characterId: customer.characterId, variant: customer.variant, pose: _pose, height: h * .4),
            ]),
          ),
          // Cashier Pip behind the counter.
          Positioned(
            left: w * .63,
            top: counterTop - h * .4,
            child: CustomerAvatar(characterId: 'pip', pose: pending.isEmpty ? CustomerPose.happy : CustomerPose.idle, height: h * .4),
          ),
          // Counter
          Positioned(left: 0, right: 0, top: counterTop, bottom: 0, child: const CustomPaint(painter: CounterPainter())),
          // Conveyor belt with units
          Positioned(
            left: w * .17,
            width: w * .37,
            top: counterTop - h * .02,
            height: h * .1,
            child: AnimatedBuilder(
              animation: _belt,
              builder: (_, _) => CustomPaint(painter: ConveyorPainter(pending.isEmpty ? 0 : _belt.value)),
            ),
          ),
          Positioned(
            left: w * .18,
            width: w * .35,
            top: counterTop - h * .2,
            height: h * .22,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final unit in pending)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4 * u),
                      child: _BeltItem(
                        product: s.catalog[unit.productId],
                        size: h * .14,
                        showBarcode: !junior,
                        onTap: (from) => _scan(unit, from: from),
                        unit: unit,
                      ),
                    ),
                ]),
              ),
            ),
          ),
          // Scanner (drop target)
          Positioned(
            left: w * .54,
            top: counterTop - h * .08,
            width: h * .18,
            height: h * .18,
            child: DragTarget<CheckoutUnit>(
              onAcceptWithDetails: (d) => _scan(d.data),
              builder: (_, cand, _) => AnimatedBuilder(
                animation: _flash,
                builder: (_, _) => Container(
                  key: _scannerKey,
                  child: CustomPaint(
                    painter: ScannerPainter(
                      flash: _flash.isAnimating ? 1 - _flash.value : 0,
                      glow: cand.isNotEmpty ? 1 : 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Register display
          Positioned(
            left: w * .6,
            top: counterTop - h * .2,
            width: h * .3,
            height: h * .26,
            child: CustomPaint(painter: RegisterPainter(display: pending.isEmpty ? '$total' : _display)),
          ),
          // Receipt
          Positioned(
            right: w * .01,
            top: h * .02,
            width: w * .2,
            height: h * .62,
            child: CustomPaint(
              painter: const ReceiptPainter(),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14 * u, 12 * u, 14 * u, 22 * u),
                child: Column(children: [
                  Text('RECEIPT', style: context.ts(30)),
                  Expanded(
                    child: ListView(children: [
                      for (final line in receipt)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 2 * u),
                          child: Row(children: [
                            ProductArt(s.catalog[line.productId], size: 40 * u),
                            SizedBox(width: 6 * u),
                            Expanded(
                              child: Text(
                                '${line.quantity} × ${line.unitPrice}${line.grams != null && !junior ? '  (${ProduceScaleService.format(line.grams!)})' : ''}',
                                style: context.ts(22),
                              ),
                            ),
                            Text('${line.lineTotal}', style: context.ts(26)),
                          ]),
                        ),
                    ]),
                  ),
                  Container(height: 2, color: Palette.graphite),
                  Row(children: [
                    Text('TOTAL', style: context.ts(30)),
                    const Spacer(),
                    SizedBox.square(dimension: 32 * u, child: const CustomPaint(painter: MoneyPainter(1))),
                    SizedBox(width: 4 * u),
                    Text('$total', style: context.ts(36, color: Palette.tomato)),
                  ]),
                ]),
              ),
            ),
          ),
          // Controls
          Positioned(
            right: w * .02,
            bottom: h * .04,
            child: Row(children: [
              if (pending.isNotEmpty && (junior || progress.settings.autoCheckoutHelper))
                SketchButton(label: 'Auto-scan', icon: SketchIconType.scan, color: Palette.sky, size: .85, onTap: _autoScan),
              SizedBox(width: 12 * u),
              SketchButton(
                label: 'Take payment',
                icon: SketchIconType.coin,
                color: Palette.green,
                enabled: pending.isEmpty,
                sound: Sfx.register,
                onTap: () {
                  if (!c.finishScanning()) {
                    GentleHint.show(context, 'Scan every item on the belt first!', ref: ref);
                  }
                },
              ),
            ]),
          ),
          if (pending.isNotEmpty && checkout.scannedItems.isEmpty)
            Positioned(
              left: w * .2,
              top: counterTop - h * .2,
              child: TutorialHand(size: h * .12, drag: Offset(w * .32, 0)),
            ),
          Positioned(
            left: w * .03,
            bottom: h * .06,
            child: Text(
              pending.isEmpty ? 'Everything is scanned!' : 'Drag or tap each item across the scanner',
              style: context.ts(32, color: Palette.white),
            ),
          ),
        ]);
      }),
    );
  }
}

class _BeltItem extends StatelessWidget {
  const _BeltItem({required this.product, required this.size, required this.showBarcode, required this.onTap, required this.unit});
  final ProductDefinition product;
  final double size;
  final bool showBarcode;
  final CheckoutUnit unit;
  final void Function(Offset from) onTap;

  @override
  Widget build(BuildContext context) {
    final art = Column(mainAxisSize: MainAxisSize.min, children: [
      ProductArt(product, size: size),
      if (showBarcode) BarcodeStripe(product.barcodeId, width: size * .7, height: size * .18),
    ]);
    return Draggable<CheckoutUnit>(
      data: unit,
      feedback: ProductArt(product, size: size * 1.1),
      childWhenDragging: Opacity(opacity: .3, child: art),
      child: GestureDetector(onTapUp: (d) => onTap(d.globalPosition), child: art),
    );
  }
}
