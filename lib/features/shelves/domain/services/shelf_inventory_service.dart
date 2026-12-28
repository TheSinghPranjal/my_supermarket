import '../../../products/domain/entities/product_definition.dart';
import '../../../warehouse/domain/warehouse.dart';
import '../entities/shelf.dart';

typedef Shelves = Map<String, Shelf>;

enum ShelfOutcome { ok, emptySlot, unknownShelf, wrongShelf, wrongSlot, slotFull, noBackroomStock }

class ShelfResult {
  const ShelfResult(this.shelves, this.outcome, {this.warehouse});
  final Shelves shelves;
  final ShelfOutcome outcome;
  final WarehouseState? warehouse;
  bool get ok => outcome == ShelfOutcome.ok;
}

/// Shelf stock rules. Quantities can never go below zero or above capacity.
class ShelfInventoryService {
  const ShelfInventoryService();

  /// A customer (or the player) takes one unit from a slot.
  ShelfResult take(Shelves shelves, String shelfId, int slotIndex) {
    final shelf = shelves[shelfId];
    if (shelf == null || slotIndex < 0 || slotIndex >= shelf.shelfSlots.length) {
      return ShelfResult(shelves, ShelfOutcome.unknownShelf);
    }
    final slot = shelf.shelfSlots[slotIndex];
    if (slot.quantity <= 0) return ShelfResult(shelves, ShelfOutcome.emptySlot);
    return ShelfResult(
        {...shelves, shelfId: shelf.withSlotQuantity(slotIndex, slot.quantity - 1)},
        ShelfOutcome.ok);
  }

  /// Puts an unwanted product back on its home slot; overflow goes to the
  /// backroom so nothing is ever lost.
  ShelfResult returnItem(Shelves shelves, WarehouseState warehouse, ProductDefinition p) {
    final shelf = shelves[p.defaultShelfId];
    final idx = shelf?.slotIndexOf(p.productId) ?? -1;
    if (shelf == null || idx < 0) {
      return ShelfResult(shelves, ShelfOutcome.unknownShelf, warehouse: warehouse);
    }
    final slot = shelf.shelfSlots[idx];
    if (slot.quantity >= shelf.shelfCapacity) {
      return ShelfResult(shelves, ShelfOutcome.ok,
          warehouse: warehouse.addStock(p.productId, 1));
    }
    return ShelfResult({...shelves, shelf.shelfId: shelf.withSlotQuantity(idx, slot.quantity + 1)},
        ShelfOutcome.ok,
        warehouse: warehouse);
  }

  /// Validates a placement without changing anything.
  ShelfOutcome checkPlacement(Shelves shelves, String shelfId, int slotIndex, ProductDefinition p) {
    final shelf = shelves[shelfId];
    if (shelf == null || slotIndex < 0 || slotIndex >= shelf.shelfSlots.length) {
      return ShelfOutcome.unknownShelf;
    }
    if (!shelf.allowedCategories.contains(p.category)) return ShelfOutcome.wrongShelf;
    final slot = shelf.shelfSlots[slotIndex];
    if (slot.productId != p.productId) return ShelfOutcome.wrongSlot;
    if (slot.quantity >= shelf.shelfCapacity) return ShelfOutcome.slotFull;
    return ShelfOutcome.ok;
  }

  /// Adds one unit to a slot (no backroom involved; used by setup and tests).
  ShelfResult place(Shelves shelves, String shelfId, int slotIndex, ProductDefinition p) {
    final check = checkPlacement(shelves, shelfId, slotIndex, p);
    if (check != ShelfOutcome.ok) return ShelfResult(shelves, check);
    final shelf = shelves[shelfId]!;
    final slot = shelf.shelfSlots[slotIndex];
    return ShelfResult({...shelves, shelfId: shelf.withSlotQuantity(slotIndex, slot.quantity + 1)},
        ShelfOutcome.ok);
  }

  /// Applies a new per-slot capacity (after an upgrade).
  Shelves withCapacity(Shelves shelves, int Function(Shelf) capacityFor) => {
        for (final e in shelves.entries) e.key: e.value.copyWith(capacity: capacityFor(e.value)),
      };

  /// Sets every slot on [shelfId] to at most [leave] units, returning the new
  /// shelves (used by mission setup: "lots of shoppers bought these").
  Shelves drain(Shelves shelves, String shelfId, {int leave = 1}) {
    final shelf = shelves[shelfId];
    if (shelf == null) return shelves;
    final slots = [
      for (final s in shelf.shelfSlots) s.withQuantity(s.quantity < leave ? s.quantity : leave),
    ];
    return {...shelves, shelfId: shelf.copyWith(slots: slots)};
  }

  /// Units needed to fill a shelf, per product.
  Map<String, int> deficit(Shelf shelf) => {
        for (final s in shelf.shelfSlots)
          if (s.quantity < shelf.shelfCapacity) s.productId: shelf.shelfCapacity - s.quantity,
      };

  int stockOf(Shelves shelves, ProductDefinition p) {
    final shelf = shelves[p.defaultShelfId];
    final idx = shelf?.slotIndexOf(p.productId) ?? -1;
    return idx < 0 ? 0 : shelf!.shelfSlots[idx].quantity;
  }
}

/// Moves backroom stock onto shelves.
class ShelfRestockService {
  const ShelfRestockService([this.inventory = const ShelfInventoryService()]);
  final ShelfInventoryService inventory;

  ShelfResult restock(Shelves shelves, WarehouseState warehouse, String shelfId,
      int slotIndex, ProductDefinition p) {
    final check = inventory.checkPlacement(shelves, shelfId, slotIndex, p);
    if (check != ShelfOutcome.ok) return ShelfResult(shelves, check, warehouse: warehouse);
    if ((warehouse.stock[p.productId] ?? 0) <= 0) {
      return ShelfResult(shelves, ShelfOutcome.noBackroomStock, warehouse: warehouse);
    }
    final placed = inventory.place(shelves, shelfId, slotIndex, p);
    return ShelfResult(placed.shelves, ShelfOutcome.ok,
        warehouse: warehouse.addStock(p.productId, -1));
  }
}
