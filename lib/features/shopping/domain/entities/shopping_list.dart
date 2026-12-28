class ShoppingListItem {
  const ShoppingListItem({
    required this.productId,
    required this.requiredQuantity,
    this.collectedQuantity = 0,
  });

  final String productId;
  final int requiredQuantity;
  final int collectedQuantity;

  bool get completed => collectedQuantity >= requiredQuantity;

  ShoppingListItem withCollected(int q) => ShoppingListItem(
        productId: productId,
        requiredQuantity: requiredQuantity,
        collectedQuantity: q.clamp(0, requiredQuantity),
      );

  Map<String, Object?> toJson() =>
      {'p': productId, 'r': requiredQuantity, 'c': collectedQuantity};

  static ShoppingListItem fromJson(Map<String, Object?> j) => ShoppingListItem(
        productId: j['p'].toString(),
        requiredQuantity: (j['r'] as num).toInt(),
        collectedQuantity: (j['c'] as num?)?.toInt() ?? 0,
      );
}

enum ShoppingListStatus { active, complete }

class ShoppingList {
  const ShoppingList({
    required this.listId,
    required this.customerId,
    required this.requestedItems,
  });

  final String listId;
  final String customerId;
  final List<ShoppingListItem> requestedItems;

  List<ShoppingListItem> get completedItems =>
      requestedItems.where((i) => i.completed).toList();

  ShoppingListStatus get status => requestedItems.every((i) => i.completed)
      ? ShoppingListStatus.complete
      : ShoppingListStatus.active;

  bool get isComplete => status == ShoppingListStatus.complete;
  int get totalRequired => requestedItems.fold(0, (a, i) => a + i.requiredQuantity);
  int get totalCollected => requestedItems.fold(0, (a, i) => a + i.collectedQuantity);
  double get progress => totalRequired == 0 ? 1 : totalCollected / totalRequired;

  ShoppingListItem? itemFor(String productId) {
    for (final i in requestedItems) {
      if (i.productId == productId) return i;
    }
    return null;
  }

  ShoppingList withItems(List<ShoppingListItem> items) =>
      ShoppingList(listId: listId, customerId: customerId, requestedItems: items);

  Map<String, Object?> toJson() => {
        'id': listId,
        'cust': customerId,
        'items': [for (final i in requestedItems) i.toJson()],
      };

  static ShoppingList fromJson(Map<String, Object?> j) => ShoppingList(
        listId: j['id'].toString(),
        customerId: j['cust'].toString(),
        requestedItems: [
          for (final i in (j['items'] as List? ?? const []))
            ShoppingListItem.fromJson((i as Map).cast<String, Object?>()),
        ],
      );
}
