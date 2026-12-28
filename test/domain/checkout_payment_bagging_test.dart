import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/bagging/domain/bagging.dart';
import 'package:my_supermarket/features/checkout/domain/checkout.dart';
import 'package:my_supermarket/features/payment/domain/payment.dart';
import 'package:my_supermarket/features/products/domain/entities/product_definition.dart';
import 'package:my_supermarket/features/trolley/domain/trolley.dart';
import 'package:my_supermarket/features/weighing/domain/weighing.dart';

import '../helpers.dart';

void main() {
  final cat = services.catalog;
  const trolley = ShoppingTrolley(
      trolleyId: 't', collectedProducts: {'apple': 2, 'milk': 1}, order: ['apple', 'milk']);

  group('Weighing', () {
    final scale = services.scale;
    test('deterministic weights and labels', () {
      expect(scale.itemsToWeigh(trolley), ['apple']);
      var w = scale.place(const WeighingState(), trolley, 'apple').state;
      expect(scale.weigh(w, trolley).outcome, WeighOutcome.notEnough);
      w = scale.place(w, trolley, 'apple').state;
      expect(scale.place(w, trolley, 'apple').outcome, WeighOutcome.tooMany);
      expect(scale.currentGrams(w), 300);
      final r = scale.weigh(w, trolley);
      expect(r.outcome, WeighOutcome.weighed);
      expect(r.grams, 300);
      expect(r.state.labels.single.grams, 300);
      expect(scale.allWeighed(r.state, trolley), isTrue);
      expect(scale.place(r.state, trolley, 'milk').outcome, WeighOutcome.notWeighable);
    });
    test('formatting and comparisons', () {
      expect(ProduceScaleService.format(450), '450 g');
      expect(ProduceScaleService.format(1200), '1.2 kg');
      expect(ProduceScaleService.format(2000), '2 kg');
      expect(scale.compare('apple', 1, 'orange', 1), -1);
    });
  });

  group('Checkout', () {
    final svc = services.checkout;
    test('scan, receipt, total and duplicate protection', () {
      var c = svc.start('c', 's', trolley);
      expect(c.units.length, 3);
      final first = c.units.first.unitId;
      c = svc.scanUnit(c, first).checkout;
      expect(svc.scanUnit(c, first).outcome, ScanOutcome.duplicate);
      expect(svc.scanUnit(c, 'nope').outcome, ScanOutcome.invalid);
      while (svc.nextUnscanned(c) != null) {
        c = svc.scanUnit(c, svc.nextUnscanned(c)!).checkout;
      }
      expect(c.subtotal(cat), 2 * 2 + 2);
      final receipt = c.receipt(cat);
      expect(receipt.map((l) => l.productId), ['apple', 'milk']);
      expect(receipt.first.quantity, 2);
      expect(services.checkoutValidator.validateForPayment(c, trolley), isEmpty);
    });
    test('validator blocks unscanned and unweighed items', () {
      final c = svc.start('c', 's', trolley, requireWeighing: true);
      final issues = services.checkoutValidator.validateForPayment(c, trolley);
      expect(issues, containsAll([CheckoutIssue.unscannedItems, CheckoutIssue.notWeighed]));
      expect(svc.scanUnit(c, c.units.first.unitId).outcome, ScanOutcome.needsWeighing);
      expect(services.checkoutValidator.validateForCompletion(paid: false, allBagged: true),
          [CheckoutIssue.notPaid]);
    });
    test('barcode scanner resolves configured identities only', () {
      expect(services.scanner.scan(cat['milk'].barcodeId)!.productId, 'milk');
      expect(services.scanner.scan('HC000000'), isNull);
    });
  });

  group('Payment', () {
    const pay = PaymentSimulationService();
    test('exact coins and multiple coins', () {
      var p = pay.start(PaymentMethod.coins, 8);
      p = pay.insert(p, 5).payment;
      expect(pay.complete(p).outcome, PaymentOutcome.notReady);
      final r = pay.insert(pay.insert(p, 2).payment, 1);
      expect(r.outcome, PaymentOutcome.exact);
      final done = pay.complete(r.payment);
      expect(done.outcome, PaymentOutcome.completed);
      expect(pay.complete(done.payment).outcome, PaymentOutcome.alreadyComplete);
      expect(pay.insert(done.payment, 1).outcome, PaymentOutcome.alreadyComplete);
    });
    test('notes with automatic change', () {
      final r = pay.insert(pay.start(PaymentMethod.notes, 14), 20);
      expect(r.payment.changeDue, 6);
      expect(pay.complete(r.payment).outcome, PaymentOutcome.completed);
    });
    test('card simulation', () {
      final p = pay.start(PaymentMethod.card, 9);
      expect(pay.complete(p).outcome, PaymentOutcome.notReady);
      final r = pay.tapCard(p);
      expect(r.outcome, PaymentOutcome.cardApproved);
      expect(pay.complete(r.payment).outcome, PaymentOutcome.completed);
    });
    test('change calculation with friendly feedback', () {
      var p = pay.start(PaymentMethod.change, 13);
      expect(p.customerGave, 20);
      expect(p.changeDue, 7);
      expect(pay.giveChange(p, 5).outcome, PaymentOutcome.needMore);
      p = pay.giveChange(p, 5).payment;
      expect(pay.giveChange(p, 5).outcome, PaymentOutcome.tooMuch);
      p = pay.giveChange(p, 2).payment;
      expect(p.changeSelected, 7);
      expect(pay.complete(p).outcome, PaymentOutcome.completed);
    });
    test('help fills exact amounts', () {
      expect(pay.breakdown(18), [10, 5, 2, 1]);
      final helped = pay.help(pay.start(PaymentMethod.change, 23));
      expect(helped.changeSelected, helped.changeDue);
      expect(pay.canComplete(pay.help(pay.start(PaymentMethod.coins, 17))), isTrue);
    });
  });

  group('Bagging', () {
    final bag = services.bagging;
    final units = [
      const CheckoutUnit('w#0', 'watermelon', scanned: true),
      const CheckoutUnit('g#0', 'grapes', scanned: true),
      const CheckoutUnit('m#0', 'milk', scanned: true),
    ];
    test('bags by category, rejects wrong bag', () {
      final s = bag.start(units);
      expect(s.bags.map((b) => b.category), [BagGroup.fresh, BagGroup.cold]);
      expect(bag.place(s, 'm#0', 'fresh_0', explorer: false).outcome, BagOutcome.wrongBag);
      expect(bag.place(s, 'm#0', 'cold_0', explorer: false).outcome, BagOutcome.placed);
    });
    test('explorer heavy-on-fragile rule can be fixed by unbagging', () {
      var s = bag.start(units);
      s = bag.place(s, 'g#0', 'fresh_0', explorer: true).state;
      expect(bag.place(s, 'w#0', 'fresh_0', explorer: true).outcome, BagOutcome.heavyOnFragile);
      expect(bag.place(s, 'w#0', 'fresh_0', explorer: false).outcome, BagOutcome.placed);
      s = bag.unbag(s, 'g#0').state;
      s = bag.place(s, 'w#0', 'fresh_0', explorer: true).state;
      s = bag.place(s, 'g#0', 'fresh_0', explorer: true).state;
      expect(s.bags.first.products, ['w#0', 'g#0']);
    });
    test('hand over only when everything is packed, exactly once', () {
      var s = bag.start(units);
      expect(bag.handOver(s).outcome, BagOutcome.notReady);
      s = bag.autoPack(s);
      expect(s.allBagged, isTrue);
      final r = bag.handOver(s);
      expect(r.state.handedOver, isTrue);
      expect(bag.place(r.state, 'm#0', 'cold_0', explorer: false).outcome, BagOutcome.alreadyBagged);
    });
  });
}
