import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/shopping/domain/entities/shopping_session.dart';
import 'package:my_supermarket/features/shopping/domain/services/shopping_services.dart';
import 'package:my_supermarket/features/trolley/domain/trolley.dart';
import 'package:my_supermarket/features/warehouse/domain/warehouse.dart';

import '../helpers.dart';

void main() {
  const lists = ShoppingListManager();
  const mgr = ShoppingSessionManager();
  final cat = services.catalog;
  final shelves = services.layout.shelves;

  (String, int) home(String id) {
    final p = cat[id];
    return (p.defaultShelfId, shelves[p.defaultShelfId]!.slotIndexOf(id));
  }

  ShoppingSession session({Map<String, int> items = const {'apple': 2, 'milk': 1}, int cap = 30}) =>
      ShoppingSession(
        sessionId: 's',
        customerId: 'milo',
        shoppingList: lists.create('l', 'milo', items),
        trolley: ShoppingTrolley(trolleyId: 't', capacity: cap),
      );

  test('shopping list generation and junior trimming', () {
    final l = lists.create('l', 'milo', {'apple': 2, 'milk': 1, 'bread': 0});
    expect(l.requestedItems.length, 2);
    expect(l.totalRequired, 3);
    expect(lists.trimForJunior({'a': 5, 'b': 1, 'c': 2, 'd': 1}), {'a': 3, 'b': 1, 'c': 2});
  });

  test('picking a listed product updates shelf, trolley and list', () {
    final (sid, idx) = home('apple');
    final r = mgr.pick(shelves, session(), sid, idx);
    expect(r.outcome, PickOutcome.added);
    expect(r.session.trolley.quantityOf('apple'), 1);
    expect(r.session.shoppingList!.itemFor('apple')!.collectedQuantity, 1);
    expect(r.shelves[sid]!.shelfSlots[idx].quantity, 5);
  });

  test('wrong product is rejected and nothing changes', () {
    final (sid, idx) = home('bread');
    final r = mgr.pick(shelves, session(), sid, idx);
    expect(r.outcome, PickOutcome.notOnList);
    expect(r.session.trolley.isEmpty, isTrue);
    expect(identical(r.shelves, shelves), isTrue);
  });

  test('cannot collect more than requested; completing the list', () {
    final (a, ai) = home('apple');
    final (m, mi) = home('milk');
    var s = session();
    var sh = shelves;
    for (final step in [(a, ai), (a, ai)]) {
      final r = mgr.pick(sh, s, step.$1, step.$2);
      s = r.session;
      sh = r.shelves;
    }
    expect(s.shoppingList!.itemFor('apple')!.completed, isTrue);
    expect(mgr.pick(sh, s, a, ai).outcome, PickOutcome.alreadyEnough);
    final done = mgr.pick(sh, s, m, mi);
    expect(done.outcome, PickOutcome.listComplete);
    expect(done.session.canCheckout, isTrue);
  });

  test('remove/return product puts it back and un-ticks the list', () {
    final (a, ai) = home('apple');
    final r = mgr.pick(shelves, session(), a, ai);
    final back = mgr.returnToShelf(r.shelves, const WarehouseState(), r.session, 'apple', cat);
    expect(back.ok, isTrue);
    expect(back.session.trolley.quantityOf('apple'), 0);
    expect(back.session.shoppingList!.itemFor('apple')!.collectedQuantity, 0);
    expect(back.shelves[a]!.shelfSlots[ai].quantity, 6);
    expect(mgr.returnToShelf(shelves, const WarehouseState(), session(), 'apple', cat).ok, isFalse);
  });

  test('trolley capacity and free play extras', () {
    final (a, ai) = home('apple');
    final full = mgr.pick(shelves, session(cap: 0), a, ai);
    expect(full.outcome, PickOutcome.trolleyFull);
    const free = ShoppingSession(sessionId: 'f', customerId: 'ollie', trolley: ShoppingTrolley(trolleyId: 't'));
    final (b, bi) = home('bread');
    final r = mgr.pick(shelves, free, b, bi);
    expect(r.outcome, PickOutcome.added);
    expect(r.session.canCheckout, isTrue);
  });

  test('empty slot is reported', () {
    final (a, ai) = home('apple');
    final drained = services.shelfInventory.drain(shelves, a, leave: 0);
    expect(mgr.pick(drained, session(), a, ai).outcome, PickOutcome.emptySlot);
  });
}
