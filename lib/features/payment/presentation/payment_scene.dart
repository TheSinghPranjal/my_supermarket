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
import '../domain/payment.dart';

class MoneyPiece extends StatelessWidget {
  const MoneyPiece(this.value, {super.key, this.size = 90});
  final int value;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: value >= 10 ? size * 1.6 : size,
        height: size * (value >= 10 ? .9 : 1),
        child: CustomPaint(painter: MoneyPainter(value)),
      );
}

class PaymentScene extends ConsumerStatefulWidget {
  const PaymentScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<PaymentScene> createState() => _PaymentSceneState();
}

class _PaymentSceneState extends ConsumerState<PaymentScene> with SingleTickerProviderStateMixin {
  late final AnimationController _drawer = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  final _drawerKey = GlobalKey();
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void dispose() {
    _drawer.dispose();
    super.dispose();
  }

  void _feedback(PaymentOutcome o) {
    final audio = ref.read(audioProvider);
    switch (o) {
      case PaymentOutcome.exact:
        audio.play(Sfx.coin);
        GentleHint.show(context, 'Exactly right!', color: Palette.mint, ref: ref);
      case PaymentOutcome.needMore:
        audio.play(Sfx.coin);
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

  Future<void> _complete() async {
    final o = c.completePayment();
    if (o == PaymentOutcome.completed) {
      ref.read(audioProvider).play(Sfx.register);
      await _drawer.forward();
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
    final junior = progress.isJunior;
    final customer = s.customers[run.session?.customerId ?? 'milo'];

    return SceneScaffold(
      background: CheckoutScenePainter(s.progression.lookFor(progress)),
      title: widget.title ?? 'Pay',
      onHome: widget.onHome,
      actions: [
        if (p != null && p.paymentMethod != PaymentMethod.auto)
          RoundSketchButton(SketchIconType.help, size: .8, semantic: 'Help me', onTap: () {
            c.paymentHelp();
            ref.read(audioProvider).play(Sfx.coin);
          }),
      ],
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(children: [
          Positioned(left: 0, right: 0, top: h * .62, bottom: 0, child: const CustomPaint(painter: CounterPainter())),
          // Customer
          Positioned(
            left: w * .02,
            bottom: h * .3,
            child: Column(children: [
              SpeechBubble(child: Text(_customerLine(p, total), style: context.ts(30))),
              CustomerAvatar(characterId: customer.characterId, variant: customer.variant,
                  pose: p?.completed == true ? CustomerPose.thankful : CustomerPose.waiting, height: h * .42),
            ]),
          ),
          // Register with drawer
          Positioned(
            left: w * .36,
            top: h * .3,
            width: h * .45,
            height: h * .38,
            child: AnimatedBuilder(
              animation: _drawer,
              builder: (_, _) => Container(
                key: _drawerKey,
                child: CustomPaint(painter: RegisterPainter(drawerOpen: _drawer.value, display: '$total')),
              ),
            ),
          ),
          Positioned(
            left: w * .3,
            top: h * .04,
            width: w * .42,
            child: SketchPanel(
              color: Palette.white,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Total: ', style: context.ts(44)),
                  Text('$total', style: context.ts(60, color: Palette.tomato)),
                  Text(' Happy Coins', style: context.ts(36)),
                ]),
                if (p != null) _status(context, p),
              ]),
            ),
          ),
          // Right side: method or money
          Positioned(
            right: w * .02,
            top: h * .02,
            width: w * .3,
            bottom: h * .02,
            child: p == null ? _chooser(context, total) : _methodPanel(context, p, junior),
          ),
        ]);
      }),
    );
  }

  String _customerLine(PaymentSimulation? p, int total) {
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

  Widget _status(BuildContext context, PaymentSimulation p) {
    final u = context.u;
    return switch (p.paymentMethod) {
      PaymentMethod.coins || PaymentMethod.notes => Column(children: [
          Text('Paid: ${p.amountGiven} of ${p.totalValue}', style: context.ts(36)),
          if (p.changeDue > 0) Text('The till gives back ${p.changeDue} change', style: context.ts(28, color: Palette.darkGreen)),
          SizedBox(height: 6 * u),
          Wrap(spacing: 6 * u, runSpacing: 4 * u, children: [for (final v in p.inserted) MoneyPiece(v, size: 50 * u)]),
        ]),
      PaymentMethod.change => Column(children: [
          Text('Customer gave ${p.customerGave}. Change to give: ${p.changeDue}', style: context.ts(32)),
          Text('You picked: ${p.changeSelected}', style: context.ts(36, color: p.changeSelected == p.changeDue ? Palette.darkGreen : Palette.graphite)),
          Wrap(spacing: 6 * u, children: [for (final v in p.changeGiven) MoneyPiece(v, size: 50 * u)]),
        ]),
      PaymentMethod.card => Text(p.cardTapped ? 'Card accepted!' : 'Drag the Happy Card to the terminal', style: context.ts(32)),
      PaymentMethod.auto => Text('The customer is paying…', style: context.ts(32)),
    };
  }

  Widget _chooser(BuildContext context, int total) {
    final u = context.u;
    return SketchPanel(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('How will they pay?', style: context.ts(40)),
        SizedBox(height: 10 * u),
        for (final m in [PaymentMethod.coins, PaymentMethod.notes, PaymentMethod.card, PaymentMethod.change, PaymentMethod.auto])
          Padding(
            padding: EdgeInsets.only(bottom: 10 * u),
            child: SketchButton(
              label: m.label,
              width: double.infinity,
              size: .8,
              color: switch (m) {
                PaymentMethod.coins => Palette.cheese,
                PaymentMethod.notes => Palette.green,
                PaymentMethod.card => Palette.purple,
                PaymentMethod.change => Palette.sky,
                PaymentMethod.auto => Palette.peach,
              },
              onTap: () => c.choosePaymentMethod(m),
            ),
          ),
      ]),
    );
  }

  Widget _methodPanel(BuildContext context, PaymentSimulation p, bool junior) {
    final u = context.u;
    final svc = ref.read(gameServicesProvider).payments;
    final ready = svc.canComplete(p);
    Widget doneButton() => SketchButton(
          label: p.paymentMethod == PaymentMethod.auto ? 'Thank you!' : 'Done',
          icon: SketchIconType.check,
          color: Palette.green,
          enabled: ready && !p.completed,
          onTap: _complete,
        );

    switch (p.paymentMethod) {
      case PaymentMethod.auto:
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Wrap(children: [for (final v in svc.breakdown(p.totalValue)) MoneyPiece(v, size: 70 * u)]),
          SizedBox(height: 20 * u),
          doneButton(),
        ]);
      case PaymentMethod.coins:
      case PaymentMethod.notes:
        // Junior: show exactly the pieces to tap. Explorer: the whole purse.
        final pieces = junior ? svc.breakdown(p.totalValue, svc.purseFor(p.paymentMethod)) : svc.purseFor(p.paymentMethod);
        return SketchPanel(
          color: Palette.lilac,
          child: Column(children: [
            Text(junior ? 'Tap these into the till:' : 'Customer\'s purse: tap to count', style: context.ts(32)),
            SizedBox(height: 8 * u),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(spacing: 10 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
                  for (final v in pieces)
                    GestureDetector(
                      onTap: () => _feedback(c.insertMoney(v)),
                      child: MoneyPiece(v, size: 130 * u),
                    ),
                ]),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              RoundSketchButton(SketchIconType.minus, size: .7, semantic: 'Take one back', onTap: c.removeMoney),
              SizedBox(width: 10 * u),
              doneButton(),
            ]),
            if (junior && progressSettingsAuto(ref))
              Padding(
                padding: EdgeInsets.only(top: 8 * u),
                child: SketchButton(label: 'Pay for me', size: .7, color: Palette.sky, onTap: c.paymentHelp),
              ),
          ]),
        );
      case PaymentMethod.card:
        return Column(children: [
          SizedBox(
            width: 180 * u,
            height: 250 * u,
            child: DragTarget<String>(
              onAcceptWithDetails: (_) => _feedback(c.tapCard()),
              builder: (_, cand, _) => AnimatedScale(
                scale: cand.isNotEmpty ? 1.08 : 1,
                duration: const Duration(milliseconds: 150),
                child: CustomPaint(painter: CardTerminalPainter(success: p.cardTapped, waiting: cand.isNotEmpty)),
              ),
            ),
          ),
          SizedBox(height: 20 * u),
          if (!p.cardTapped)
            Draggable<String>(
              data: 'card',
              feedback: SizedBox(width: 200 * u, height: 125 * u, child: const CustomPaint(painter: HappyCardPainter())),
              childWhenDragging: SizedBox(width: 200 * u, height: 125 * u),
              child: GestureDetector(
                onTap: () => _feedback(c.tapCard()),
                child: SizedBox(width: 200 * u, height: 125 * u, child: const CustomPaint(painter: HappyCardPainter())),
              ),
            ),
          const Spacer(),
          doneButton(),
        ]);
      case PaymentMethod.change:
        return SketchPanel(
          color: Palette.mint,
          child: Column(children: [
            Text('The customer gave you:', style: context.ts(30)),
            MoneyPiece(p.customerGave, size: 80 * u),
            SizedBox(height: 8 * u),
            Text('Pick their change from the till:', style: context.ts(30)),
            Expanded(
              child: Wrap(spacing: 10 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
                for (final v in coinValues)
                  GestureDetector(onTap: () => _feedback(c.giveChange(v)), child: MoneyPiece(v, size: 130 * u)),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              RoundSketchButton(SketchIconType.minus, size: .7, semantic: 'Take one back', onTap: c.takeBackChange),
              SizedBox(width: 10 * u),
              doneButton(),
            ]),
          ]),
        );
    }
  }
}

bool progressSettingsAuto(WidgetRef ref) =>
    ref.read(gameControllerProvider).progress.settings.autoCheckoutHelper;
