import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_supermarket/core/storage/save_game_manager.dart';
import 'package:my_supermarket/features/bagging/domain/bagging.dart';
import 'package:my_supermarket/features/checkout/domain/checkout.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/game/application/game_services.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
import 'package:my_supermarket/features/payment/domain/payment.dart';
import 'package:my_supermarket/features/shelves/domain/services/shelf_inventory_service.dart';
import 'package:my_supermarket/features/shopping/domain/services/shopping_services.dart';
import 'package:my_supermarket/features/warehouse/domain/warehouse.dart';

final services = GameServices.standard();

ProviderContainer makeContainer({MemorySaveStore? store}) {
  final s = store ?? MemorySaveStore();
  return ProviderContainer(overrides: [
    gameServicesProvider.overrideWithValue(services),
    saveGameManagerProvider.overrideWithValue(SaveGameManager(s, services)),
  ]);
}

/// Plays whatever run is active to the end using only controller intents,
/// exactly like a (very tidy) child would. Throws if it gets stuck.
void playActiveRun(SupermarketGameController c, {PaymentMethod freeMethod = PaymentMethod.coins}) {
  var guard = 0;
  while (c.run != null && c.run!.result == null) {
    if (++guard > 400) throw StateError('Stuck at ${c.run!.step?.activity}');
    playOneStep(c, freeMethod: freeMethod);
  }
}

/// Completes just the current step of the active run.
void playOneStep(SupermarketGameController c, {PaymentMethod freeMethod = PaymentMethod.coins}) {
  final s = c.s;
  {
    final run = c.run!;
    final step = run.step!;
    switch (step.activity) {
      case MissionActivity.shop:
        final list = run.session!.shoppingList;
        if (list == null) {
          // free play: grab two apples and a bread
          for (final id in ['apple', 'apple', 'bread']) {
            final p = s.catalog[id];
            final idx = c.state.shelves[p.defaultShelfId]!.slotIndexOf(id);
            if (c.pickFromShelf(p.defaultShelfId, idx) == PickOutcome.emptySlot) {
              c.quickRestockSlot(p.defaultShelfId, idx);
              c.pickFromShelf(p.defaultShelfId, idx);
            }
          }
        } else {
          for (final item in list.requestedItems) {
            final p = s.catalog[item.productId];
            final idx = c.state.shelves[p.defaultShelfId]!.slotIndexOf(p.productId);
            var tries = 0;
            while (!(c.run!.session!.shoppingList!.itemFor(p.productId)!.completed)) {
              if (++tries > 20) throw StateError('Cannot collect ${p.productId}');
              final o = c.pickFromShelf(p.defaultShelfId, idx);
              if (o == PickOutcome.emptySlot) c.quickRestockSlot(p.defaultShelfId, idx);
            }
          }
        }
        if (!c.finishShopping()) throw StateError('finishShopping refused');
      case MissionActivity.weigh:
        final t = run.session!.trolley;
        for (final id in s.scale.itemsToWeigh(t)) {
          for (var i = 0; i < t.quantityOf(id); i++) {
            c.placeOnScale(id);
          }
          c.pressWeigh();
        }
        if (!c.finishWeighing()) throw StateError('finishWeighing refused');
      case MissionActivity.scan:
        String? u;
        while ((u = c.nextUnscanned()) != null) {
          final o = c.scanUnit(u!);
          if (o != ScanOutcome.scanned) throw StateError('Scan failed: $o');
        }
        if (!c.finishScanning()) throw StateError('finishScanning refused ${c.checkoutIssues()}');
      case MissionActivity.pay:
        if (c.run!.payment == null) c.choosePaymentMethod(freeMethod);
        final p = c.run!.payment!;
        switch (p.paymentMethod) {
          case PaymentMethod.coins:
            for (final v in s.payments.breakdown(p.totalValue, coinValues)) {
              c.insertMoney(v);
            }
          case PaymentMethod.notes:
            for (final v in s.payments.breakdown(p.totalValue)) {
              c.insertMoney(v);
            }
          case PaymentMethod.card:
            c.tapCard();
          case PaymentMethod.change:
            for (final v in s.payments.breakdown(p.changeDue, coinValues)) {
              c.giveChange(v);
            }
          case PaymentMethod.auto:
            break;
        }
        final o = c.completePayment();
        if (o != PaymentOutcome.completed) throw StateError('Payment: $o');
      case MissionActivity.bag:
        final b = c.run!.bagging!;
        int w(CheckoutUnit u) {
          final p = s.catalog[u.productId];
          return p.heavy ? 0 : (p.fragile ? 2 : 1);
        }
        final units = [...b.unpacked]..sort((a, z) => w(a).compareTo(w(z)));
        for (final u in units) {
          final bag = s.bagging.suggestBag(c.run!.bagging!, u.unitId)!;
          final o = c.placeInBag(u.unitId, bag);
          if (o != BagOutcome.placed) throw StateError('Bag: $o for ${u.productId}');
        }
        if (!c.handOverBags()) throw StateError('handOver refused');
      case MissionActivity.delivery:
        c.openTruckDoor();
        for (final box in c.state.warehouse.boxes.where((b) => b.state == BoxState.inTruck).toList()) {
          c.unloadBox(box.boxId);
        }
        for (final box in c.state.warehouse.boxes.where((b) => b.state == BoxState.stored).toList()) {
          c.openBox(box.boxId);
        }
        if (!c.finishDelivery()) throw StateError('finishDelivery refused');
      case MissionActivity.restock:
        final shelfId = c.restockShelfId!;
        final shelf = c.state.shelves[shelfId]!;
        for (var i = 0; i < shelf.shelfSlots.length; i++) {
          while (c.state.shelves[shelfId]!.shelfSlots[i].quantity < shelf.shelfCapacity) {
            final o = c.restockSlot(shelfId, i, shelf.shelfSlots[i].productId);
            if (o != ShelfOutcome.ok) throw StateError('Restock: $o');
          }
        }
        if (!c.finishRestock()) throw StateError('finishRestock refused');
      case MissionActivity.sort:
        final m = s.missions.byId(run.missionId!)!;
        for (final pid in m.taskProducts) {
          c.sortItem(pid, s.departments.forProduct(s.catalog[pid]).departmentId);
        }
        if (!c.finishTask()) throw StateError('sort finish refused');
      case MissionActivity.decorate:
        c.chooseDecoration('flowers');
        if (!c.finishTask()) throw StateError('decorate finish refused');
      case MissionActivity.clean:
      case MissionActivity.claw:
      case MissionActivity.popcorn:
      case MissionActivity.samples:
      case MissionActivity.flowers:
      case MissionActivity.giftWrap:
        for (var i = 0; i < c.run!.task.target; i++) {
          c.taskProgress('t$i');
        }
        if (!c.finishTask()) throw StateError('${step.activity} finish refused');
    }
  }
}
