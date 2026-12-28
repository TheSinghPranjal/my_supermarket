import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/checkout_art.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';
import '../../shopping/presentation/aisle_art.dart' show BrightArt, aisleDir, greyFilter;
import '../domain/payment.dart';

/// Artwork cut by tools/build_paid_art.py; rects below are in pixels of the
/// original picture (assets/source/paid.png).
const _dir = 'assets/images/paid';
const _ink = Color(0xFF3B0A63);

class MoneyPiece extends StatelessWidget {
  const MoneyPiece(this.value, {super.key, this.size = 90});
  final int value;
  final double size;

  static double widthOf(int value, double size) => value >= 10 ? size * 1.6 : size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widthOf(value, size),
        height: size * (value >= 10 ? .9 : 1),
        child: BrightArt(child: CustomPaint(painter: MoneyPainter(value))),
      );
}

/// The till. When the customer pays on their own this is the picture itself;
/// for the other ways to pay, the money lies on the counter instead of the
/// presents.
class PaymentScene extends ConsumerStatefulWidget {
  const PaymentScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<PaymentScene> createState() => _PaymentSceneState();
}

class _PaymentSceneState extends ConsumerState<PaymentScene> {
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in ['scene', 'tutu', 'gift', 'complete', 'thanks', 'done', 'home']) {
      precacheImage(AssetImage('$_dir/$n.webp'), context);
    }
  }

  void _feedback(PaymentOutcome o) {
    final audio = ref.read(audioProvider);
    switch (o) {
      case PaymentOutcome.exact:
        audio.play(Sfx.coin);
        GentleHint.show(context, 'Exactly right!', color: Palette.mint, ref: ref);
      case PaymentOutcome.needMore:
      case PaymentOutcome.accepted:
        audio.play(Sfx.coin);
      case PaymentOutcome.tooMuch:
        audio.play(Sfx.oops);
        GentleHint.show(context, 'That\'s a little too much. Take one back!', ref: ref);
      case PaymentOutcome.cardApproved:
        audio.play(Sfx.beep);
        GentleHint.show(context, 'Beep! Card accepted.', color: Palette.mint, ref: ref);
      default:
        break;
    }
  }

  void _complete() {
    if (c.completePayment() == PaymentOutcome.completed) {
      ref.read(audioProvider).play(Sfx.register);
    } else {
      GentleHint.show(context, 'Not quite yet! Try the help button if you like.', ref: ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    final checkout = run?.checkout;
    if (run == null || checkout == null) return const SizedBox.shrink();
    final p = run.payment;
    final total = checkout.subtotal(s.catalog);
    final auto = p?.paymentMethod == PaymentMethod.auto;
    final ready = p != null && (p.completed || s.payments.canComplete(p));
    final customer = s.customers[run.session?.customerId ?? 'milo'];

    return Scaffold(
      backgroundColor: const Color(0xFF41B4F6),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(17, 14, 1804, 822), above: 255, below: 120, belowShare: .4);
        final k = f.sx < f.sy ? f.sx : f.sy;
        Widget at(double l, double t, double r, double b, Widget child) =>
            Positioned.fromRect(rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget fit(Widget child) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: child));
        TextStyle ink(double size, [Color color = _ink]) => pictureType(size * k, color: color);
        TextStyle white(double size, Color rim) => pictureType(size * k, color: Colors.white, shadows: [
              for (final o in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1), Offset(0, 1.8)])
                Shadow(color: rim, offset: o * 2.2 * k, blurRadius: 1.5 * k),
            ]);
        Widget count(int v, String what, double l, double r) => at(
            l, 50, r, 98,
            Semantics(label: '$v $what', excludeSemantics: true, child: fit(Text('$v', style: ink(36)))));

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),

          // ---------------- TOP BAR
          at(69, 26, 172, 127, PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: widget.onHome)),
          at(296, 48, 578, 104,
              fit(Text((widget.title ?? 'Pay').replaceFirst('  (', '\n('), textAlign: TextAlign.center, style: ink(37)))),
          count(progress.coins, 'coins', 1444, 1500),
          count(progress.stars, 'stars', 1648, 1712),
          if (p != null && !auto)
            at(1250, 28, 1342, 118,
                PictureButton(asset: '$aisleDir/help.webp', label: 'Help me', sound: Sfx.coin, onTap: c.paymentHelp)),

          // ---------------- CUSTOMER
          at(
            212, 202, 438, 290,
            fit(ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 290 * k),
              child: Text(_customerLine(p), textAlign: TextAlign.center, style: ink(39).copyWith(height: 1.12)),
            )),
          ),
          if (customer.characterId == 'tutu')
            at(132, 340, 424, 676, image('tutu'))
          else
            at(
              150, 346, 418, 664,
              switch (customer.characterId) {
                final id && ('milo' || 'bella') => Image.asset('assets/images/briefing/${id == 'milo' ? 'milo_cut' : id}.webp',
                    alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium),
                final id => FittedBox(
                    alignment: Alignment.bottomCenter,
                    child: BrightArt(
                      child: CustomerAvatar(
                          characterId: id,
                          variant: customer.variant,
                          pose: auto || ready ? CustomerPose.thankful : CustomerPose.waiting,
                          height: 320),
                    ),
                  ),
              },
            ),

          // ---------------- WHAT IT COSTS
          if (auto)
            at(706, 104, 1222, 200, Semantics(label: 'Checkout complete', child: image('complete')))
          else
            at(720, 102, 1208, 180, fit(Text(ready ? 'All Paid!' : 'Time to Pay!', style: white(60, const Color(0xFF7A0632))))),
          at(
            728, 222, 1290, 304,
            Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(style: ink(52), children: [
                    const TextSpan(text: 'Total: '),
                    TextSpan(text: '$total', style: ink(78, const Color(0xFFEE1240))),
                    const TextSpan(text: ' Happy Coins'),
                  ]),
                ),
              ),
            ),
          ),
          if (auto)
            at(640, 306, 1270, 354, fit(Text('The customer has paid successfully!', style: ink(37))))
          else if (p != null)
            at(620, 304, 1276, 372, fit(_status(p, k)))
          else
            at(640, 306, 1270, 354, fit(Text('Choose a way to pay.', style: ink(37)))),
          at(662, 416, 798, 466, fit(Text('$total', style: ink(44, const Color(0xFF2FE22B))))),

          // ---------------- ON THE COUNTER
          if (auto) ...[
            at(890, 440, 1202, 662, image('gift')),
            at(1232, 475, 1722, 643, PictureButton(asset: '$_dir/thanks.webp', label: 'Thank you!', onTap: _complete)),
          ] else ...[
            at(930, 402, 1776, 652, _Tray(scale: k, child: p == null ? _chooser(k) : _money(p, k, progress.isJunior))),
            if (p != null) ...[
              if (p.paymentMethod != PaymentMethod.card)
                at(1060, 674, 1296, 804,
                    fit(_Pill(label: 'Take one back', scale: k * 1.3, onTap: p.paymentMethod == PaymentMethod.change ? c.takeBackChange : c.removeMoney))),
              if (progress.isJunior && progressSettingsAuto(ref) && !ready &&
                  (p.paymentMethod == PaymentMethod.coins || p.paymentMethod == PaymentMethod.notes))
                at(840, 674, 1040, 804, fit(_Pill(label: 'Pay for me', scale: k * 1.3, onTap: c.paymentHelp))),
              at(
                1310, 668, 1706, 806,
                Stack(fit: StackFit.expand, children: [
                  if (ready)
                    PictureButton(asset: '$_dir/done.webp', label: 'Done', onTap: _complete)
                  else
                    ColorFiltered(
                        colorFilter: greyFilter,
                        child: PictureButton(asset: '$_dir/done.webp', label: 'Done', sound: Sfx.oops, onTap: _complete)),
                  IgnorePointer(
                    child: ExcludeSemantics(
                      child: Align(
                        alignment: const Alignment(.32, -.04),
                        child: Text('Done', style: white(58, ready ? const Color(0xFF075E12) : const Color(0xFF4A4542))),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ],
        ]);
      }),
    );
  }

  String _customerLine(PaymentSimulation? p) {
    if (p == null) return 'How would you like me to pay?';
    if (p.completed) return 'Thank you!';
    return switch (p.paymentMethod) {
      PaymentMethod.auto => 'Here you go!',
      PaymentMethod.coins => 'Here are my coins. Please count them!',
      PaymentMethod.notes => 'I have notes and coins.',
      PaymentMethod.card => 'I\'ll tap my Happy Card.',
      PaymentMethod.change => 'Here is ${p.customerGave}. May I have my change?',
    };
  }

  /// How far along the paying is, with the money given so far.
  Widget _status(PaymentSimulation p, double k) {
    Widget line(String text, List<int> money, {bool right = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text, style: pictureType(36 * k, color: right ? const Color(0xFF12801B) : _ink)),
          for (final v in money) Padding(padding: EdgeInsets.only(left: 6 * k), child: MoneyPiece(v, size: 56 * k)),
        ]);
    return switch (p.paymentMethod) {
      PaymentMethod.coins || PaymentMethod.notes => line(
          'Paid: ${p.amountGiven} of ${p.totalValue}${p.changeDue > 0 ? '  (change: ${p.changeDue})' : ''}', p.inserted,
          right: p.amountGiven >= p.totalValue),
      PaymentMethod.change => line(
          'Change to give: ${p.changeDue}.  You picked: ${p.changeSelected}', p.changeGiven,
          right: p.changeSelected == p.changeDue),
      PaymentMethod.card => line(p.cardTapped ? 'Card accepted!' : 'Tap the Happy Card on the reader.', const [], right: p.cardTapped),
      PaymentMethod.auto => const SizedBox.shrink(),
    };
  }

  Widget _chooser(double k) => Column(children: [
        Text('How will they pay?', style: pictureType(38 * k, color: _ink)),
        SizedBox(height: 10 * k),
        Expanded(
          child: FittedBox(
            child: SizedBox(
              width: 800 * k,
              child: Wrap(spacing: 14 * k, runSpacing: 14 * k, alignment: WrapAlignment.center, children: [
                for (final m in [PaymentMethod.coins, PaymentMethod.notes, PaymentMethod.card, PaymentMethod.change, PaymentMethod.auto])
                  _Pill(
                    label: m.label,
                    scale: k * 1.15,
                    color: switch (m) {
                      PaymentMethod.coins => const Color(0xFFFFB800),
                      PaymentMethod.notes => const Color(0xFF2DB31C),
                      PaymentMethod.card => const Color(0xFF8A45EA),
                      PaymentMethod.change => const Color(0xFF1F8DF0),
                      PaymentMethod.auto => const Color(0xFFF2482F),
                    },
                    onTap: () => c.choosePaymentMethod(m),
                  ),
              ]),
            ),
          ),
        ),
      ]);

  /// Everything to tap for this way of paying.
  Widget _money(PaymentSimulation p, double k, bool junior) {
    final svc = ref.read(gameServicesProvider).payments;
    Widget pile(String title, List<int> values, void Function(int) onTap) => Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: pictureType(34 * k, color: _ink))),
          SizedBox(height: 6 * k),
          Expanded(child: _Pieces(values: values, largest: 128 * k, gap: 12 * k, onTap: onTap)),
        ]);

    switch (p.paymentMethod) {
      case PaymentMethod.auto:
        return const SizedBox.shrink();
      case PaymentMethod.coins:
      case PaymentMethod.notes:
        // Junior: show exactly the pieces to tap. Explorer: the whole purse.
        final purse = svc.purseFor(p.paymentMethod);
        return pile(junior ? 'Tap these into the till:' : 'Customer\'s purse: tap to count',
            junior ? svc.breakdown(p.totalValue, purse) : purse, (v) => _feedback(c.insertMoney(v)));
      case PaymentMethod.change:
        return Row(children: [
          SizedBox(
            width: 230 * k,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text('They gave you:', style: pictureType(32 * k, color: _ink))),
              SizedBox(height: 10 * k),
              MoneyPiece(p.customerGave, size: 108 * k),
            ]),
          ),
          SizedBox(width: 16 * k),
          Expanded(child: pile('Pick their change from the till:', coinValues, (v) => _feedback(c.giveChange(v)))),
        ]);
      case PaymentMethod.card:
        const card = CustomPaint(painter: HappyCardPainter());
        final size = Size(240 * k, 150 * k);
        return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          if (!p.cardTapped)
            Semantics(
              button: true,
              label: 'Happy Card',
              child: Draggable<String>(
                data: 'card',
                feedback: SizedBox.fromSize(size: size, child: card),
                childWhenDragging: SizedBox.fromSize(size: size),
                child: GestureDetector(
                  onTap: () => _feedback(c.tapCard()),
                  child: SizedBox.fromSize(size: size, child: const BrightArt(child: card)),
                ),
              ),
            ),
          AspectRatio(
            aspectRatio: .72,
            child: DragTarget<String>(
              onAcceptWithDetails: (_) => _feedback(c.tapCard()),
              builder: (_, cand, _) => AnimatedScale(
                scale: cand.isNotEmpty ? 1.08 : 1,
                duration: const Duration(milliseconds: 150),
                child: BrightArt(child: CustomPaint(painter: CardTerminalPainter(success: p.cardTapped, waiting: cand.isNotEmpty))),
              ),
            ),
          ),
        ]);
    }
  }
}

/// Cream tray on the counter, framed like the picture's panel.
class _Tray extends StatelessWidget {
  const _Tray({required this.scale, required this.child});
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1E2),
          borderRadius: BorderRadius.circular(38 * scale),
          border: Border.all(color: const Color(0xFF6A3FD0), width: 8 * scale),
          boxShadow: [BoxShadow(color: const Color(0x66502060), blurRadius: 10 * scale, offset: Offset(0, 6 * scale))],
        ),
        child: Padding(padding: EdgeInsets.fromLTRB(26 * scale, 18 * scale, 26 * scale, 20 * scale), child: child),
      );
}

/// Money laid out as large as the tray allows.
class _Pieces extends StatelessWidget {
  const _Pieces({required this.values, required this.largest, required this.gap, required this.onTap});
  final List<int> values;
  final double largest, gap;
  final void Function(int) onTap;

  bool _fits(double size, Size box) {
    var rows = 1;
    var x = 0.0;
    for (final v in values) {
      final w = MoneyPiece.widthOf(v, size);
      if (x > 0 && x + w > box.width) {
        rows++;
        x = 0;
      }
      x += w + gap;
    }
    return rows * size + (rows - 1) * gap <= box.height;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        var size = largest;
        while (size > 12 && !_fits(size, b.biggest)) {
          size *= .95;
        }
        return Center(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in values)
                Semantics(
                  button: true,
                  label: 'Pay $v',
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque, onTap: () => onTap(v), child: MoneyPiece(v, size: size)),
                ),
            ],
          ),
        );
      });
}

/// Small glossy button.
class _Pill extends ConsumerWidget {
  const _Pill({required this.label, required this.scale, required this.onTap, this.color = const Color(0xFF6C2BD9)});
  final String label;
  final double scale;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ref.read(audioProvider).play(Sfx.pop);
            onTap();
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 24 * scale, vertical: 13 * scale),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40 * scale),
              border: Border.all(color: Colors.white, width: 4 * scale),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(color, Colors.white, .22)!, Color.lerp(color, Colors.black, .14)!],
              ),
              boxShadow: [BoxShadow(color: const Color(0x66401030), blurRadius: 5 * scale, offset: Offset(0, 4 * scale))],
            ),
            child: Text(label,
                style: pictureType(30 * scale, color: Colors.white, shadows: [
                  Shadow(color: Color.lerp(color, Colors.black, .55)!, offset: Offset(0, 1.6 * scale), blurRadius: 2 * scale),
                ])),
          ),
        ),
      );
}

bool progressSettingsAuto(WidgetRef ref) =>
    ref.read(gameControllerProvider).progress.settings.autoCheckoutHelper;
