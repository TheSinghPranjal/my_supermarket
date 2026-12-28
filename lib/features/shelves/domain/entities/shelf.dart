import '../../../products/domain/entities/product_definition.dart';

enum StockState { full, ok, low, empty }

class ShelfSlot {
  const ShelfSlot({
    required this.slotId,
    required this.productId,
    required this.quantity,
    required this.position,
  });

  final String slotId;

  /// The product this slot displays (fixed planogram).
  final String productId;
  final int quantity;
  final int position;

  ShelfSlot withQuantity(int q) => ShelfSlot(
      slotId: slotId, productId: productId, quantity: q < 0 ? 0 : q, position: position);

  StockState stockState(int capacity) {
    if (quantity <= 0) return StockState.empty;
    if (quantity >= capacity) return StockState.full;
    if (quantity * 2 >= capacity) return StockState.ok;
    return StockState.low;
  }
}

class Shelf {
  const Shelf({
    required this.shelfId,
    required this.departmentId,
    required this.shelfCapacity,
    required this.allowedCategories,
    required this.shelfSlots,
    this.decoration = 'plain',
  });

  final String shelfId;
  final String departmentId;

  /// Maximum units per slot.
  final int shelfCapacity;
  final List<ProductCategory> allowedCategories;
  final List<ShelfSlot> shelfSlots;
  final String decoration;

  int get currentStock => shelfSlots.fold(0, (a, s) => a + s.quantity);
  int get totalCapacity => shelfCapacity * shelfSlots.length;

  StockState get shelfState {
    if (currentStock == 0) return StockState.empty;
    if (shelfSlots.every((s) => s.quantity >= shelfCapacity)) return StockState.full;
    if (shelfSlots.any((s) => s.quantity == 0 || s.quantity * 2 < shelfCapacity)) {
      return StockState.low;
    }
    return StockState.ok;
  }

  bool get needsRestock => shelfSlots.any((s) => s.quantity < shelfCapacity);

  int slotIndexOf(String productId) =>
      shelfSlots.indexWhere((s) => s.productId == productId);

  Shelf copyWith({List<ShelfSlot>? slots, int? capacity}) => Shelf(
        shelfId: shelfId,
        departmentId: departmentId,
        shelfCapacity: capacity ?? shelfCapacity,
        allowedCategories: allowedCategories,
        shelfSlots: slots ?? shelfSlots,
        decoration: decoration,
      );

  Shelf withSlotQuantity(int index, int q) {
    final next = List<ShelfSlot>.of(shelfSlots);
    next[index] = next[index].withQuantity(q.clamp(0, shelfCapacity));
    return copyWith(slots: next);
  }
}
