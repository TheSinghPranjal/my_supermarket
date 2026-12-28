import '../../../products/domain/services/product_catalog_service.dart';
import '../../../shelves/domain/services/shelf_inventory_service.dart';
import '../../../trolley/domain/trolley.dart';
import '../../../warehouse/domain/warehouse.dart';
import '../entities/shopping_list.dart';
import '../entities/shopping_session.dart';

enum CollectOutcome { counted, notOnList, alreadyEnough }

class CollectResult {
  const CollectResult(this.list, this.outcome);
  final ShoppingList list;
  final CollectOutcome outcome;
}

/// Builds and validates shopping lists.
class ShoppingListManager {
  const ShoppingListManager();

  ShoppingList create(String listId, String customerId, Map<String, int> items) =>
      ShoppingList(
        listId: listId,
        customerId: customerId,
        requestedItems: [
          for (final e in items.entries)
            if (e.value > 0) ShoppingListItem(productId: e.key, requiredQuantity: e.value),
        ],
      );

  /// Junior mode: at most 3 lines, at most 3 of each.
  Map<String, int> trimForJunior(Map<String, int> items) => {
        for (final e in items.entries.take(3)) e.key: e.value.clamp(1, 3),
      };

  /// Checks whether a product would count, without changing the list.
  CollectOutcome check(ShoppingList list, String productId) {
    final item = list.itemFor(productId);
    if (item == null) return CollectOutcome.notOnList;
    if (item.completed) return CollectOutcome.alreadyEnough;
    return CollectOutcome.counted;
  }

  CollectResult collect(ShoppingList list, String productId) {
    final outcome = check(list, productId);
    if (outcome != CollectOutcome.counted) return CollectResult(list, outcome);
    return CollectResult(
      list.withItems([
        for (final i in list.requestedItems)
          i.productId == productId ? i.withCollected(i.collectedQuantity + 1) : i,
      ]),
      CollectOutcome.counted,
    );
  }

  ShoppingList uncollect(ShoppingList list, String productId) => list.withItems([
        for (final i in list.requestedItems)
          i.productId == productId ? i.withCollected(i.collectedQuantity - 1) : i,
      ]);
}

enum PickOutcome {
  added,
  lineComplete,
  listComplete,
  emptySlot,
  notOnList,
  alreadyEnough,
  trolleyFull,
  invalid,
}

class PickResult {
  const PickResult(this.shelves, this.session, this.outcome, {this.productId});
  final Shelves shelves;
  final ShoppingSession session;
  final PickOutcome outcome;
  final String? productId;

  bool get accepted =>
      outcome == PickOutcome.added ||
      outcome == PickOutcome.lineComplete ||
      outcome == PickOutcome.listComplete;
}

class ReturnResult {
  const ReturnResult(this.shelves, this.warehouse, this.session, this.ok);
  final Shelves shelves;
  final WarehouseState warehouse;
  final ShoppingSession session;
  final bool ok;
}

/// One shopping action = shelf → list → trolley, applied atomically.
class ShoppingSessionManager {
  const ShoppingSessionManager({
    this.shelvesService = const ShelfInventoryService(),
    this.lists = const ShoppingListManager(),
    this.trolleys = const TrolleyManager(),
  });

  final ShelfInventoryService shelvesService;
  final ShoppingListManager lists;
  final TrolleyManager trolleys;

  PickResult pick(Shelves shelves, ShoppingSession session, String shelfId, int slotIndex) {
    final shelf = shelves[shelfId];
    if (shelf == null || slotIndex < 0 || slotIndex >= shelf.shelfSlots.length) {
      return PickResult(shelves, session, PickOutcome.invalid);
    }
    final slot = shelf.shelfSlots[slotIndex];
    final pid = slot.productId;
    if (slot.quantity <= 0) return PickResult(shelves, session, PickOutcome.emptySlot, productId: pid);

    final list = session.shoppingList;
    if (list != null) {
      final check = lists.check(list, pid);
      if (check == CollectOutcome.notOnList) {
        return PickResult(shelves, session, PickOutcome.notOnList, productId: pid);
      }
      if (check == CollectOutcome.alreadyEnough) {
        return PickResult(shelves, session, PickOutcome.alreadyEnough, productId: pid);
      }
    }
    if (session.trolley.isFull) {
      return PickResult(shelves, session, PickOutcome.trolleyFull, productId: pid);
    }

    final taken = shelvesService.take(shelves, shelfId, slotIndex);
    final trolley = trolleys.add(session.trolley, pid).trolley;
    var next = session.copyWith(trolley: trolley, department: shelf.departmentId);
    var outcome = PickOutcome.added;
    if (list != null) {
      final updated = lists.collect(list, pid).list;
      next = next.copyWith(
          list: updated,
          status: updated.isComplete ? SessionStatus.readyForCheckout : SessionStatus.shopping);
      if (updated.isComplete) {
        outcome = PickOutcome.listComplete;
      } else if (updated.itemFor(pid)!.completed) {
        outcome = PickOutcome.lineComplete;
      }
    }
    return PickResult(taken.shelves, next, outcome, productId: pid);
  }

  /// Takes a product out of the trolley and puts it back on its shelf.
  ReturnResult returnToShelf(Shelves shelves, WarehouseState warehouse,
      ShoppingSession session, String productId, ProductCatalogService catalog) {
    final removed = trolleys.remove(session.trolley, productId);
    if (removed.outcome != TrolleyOutcome.removed) {
      return ReturnResult(shelves, warehouse, session, false);
    }
    final back = shelvesService.returnItem(shelves, warehouse, catalog[productId]);
    var next = session.copyWith(trolley: removed.trolley);
    final list = session.shoppingList;
    if (list != null) {
      final updated = lists.uncollect(list, productId);
      next = next.copyWith(
          list: updated,
          status: updated.isComplete ? SessionStatus.readyForCheckout : SessionStatus.shopping);
    }
    return ReturnResult(back.shelves, back.warehouse ?? warehouse, next, true);
  }
}
