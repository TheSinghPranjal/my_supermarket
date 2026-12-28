import '../../../core/utilities/json.dart';

const defaultTrolleyCapacity = 30;
const bigTrolleyCapacity = 40;

/// Real product ids and quantities collected for a customer.
class ShoppingTrolley {
  const ShoppingTrolley({
    required this.trolleyId,
    this.collectedProducts = const {},
    this.capacity = defaultTrolleyCapacity,
    this.order = const [],
  });

  final String trolleyId;
  final Map<String, int> collectedProducts;
  final int capacity;

  /// Product ids in the order they first went in (for drawing & conveyor).
  final List<String> order;

  int get itemCount => collectedProducts.values.fold(0, (a, b) => a + b);
  bool get isFull => itemCount >= capacity;
  bool get isEmpty => itemCount == 0;
  int quantityOf(String id) => collectedProducts[id] ?? 0;

  ShoppingTrolley copyWith({Map<String, int>? products, List<String>? order, int? capacity}) =>
      ShoppingTrolley(
        trolleyId: trolleyId,
        collectedProducts: products ?? collectedProducts,
        capacity: capacity ?? this.capacity,
        order: order ?? this.order,
      );

  Map<String, Object?> toJson() =>
      {'id': trolleyId, 'p': collectedProducts, 'cap': capacity, 'o': order};

  static ShoppingTrolley fromJson(Map<String, Object?> j) {
    final products = intMap(j['p']);
    return ShoppingTrolley(
      trolleyId: j['id']?.toString() ?? 'trolley',
      collectedProducts: products,
      capacity: (j['cap'] as num?)?.toInt() ?? defaultTrolleyCapacity,
      order: stringList(j['o']).where(products.containsKey).toList(),
    );
  }
}

enum TrolleyOutcome { added, full, removed, notInTrolley }

class TrolleyResult {
  const TrolleyResult(this.trolley, this.outcome);
  final ShoppingTrolley trolley;
  final TrolleyOutcome outcome;
}

class TrolleyManager {
  const TrolleyManager();

  TrolleyResult add(ShoppingTrolley t, String productId) {
    if (t.isFull) return TrolleyResult(t, TrolleyOutcome.full);
    final order = t.order.contains(productId) ? t.order : [...t.order, productId];
    return TrolleyResult(
        t.copyWith(products: bump(t.collectedProducts, productId, 1), order: order),
        TrolleyOutcome.added);
  }

  TrolleyResult remove(ShoppingTrolley t, String productId) {
    if (t.quantityOf(productId) <= 0) return TrolleyResult(t, TrolleyOutcome.notInTrolley);
    final products = bump(t.collectedProducts, productId, -1);
    final order = products.containsKey(productId)
        ? t.order
        : t.order.where((e) => e != productId).toList();
    return TrolleyResult(t.copyWith(products: products, order: order), TrolleyOutcome.removed);
  }
}
