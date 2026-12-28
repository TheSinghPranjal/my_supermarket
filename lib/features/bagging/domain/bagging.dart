import '../../../core/utilities/json.dart';
import '../../checkout/domain/checkout.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/domain/services/product_catalog_service.dart';

const bagCapacity = 10;

class ShoppingBag {
  const ShoppingBag({required this.bagId, required this.category, this.products = const [], this.capacity = bagCapacity});
  final String bagId;
  final BagGroup category;

  /// Unit ids, bottom of the bag first.
  final List<String> products;
  final int capacity;

  bool get isFull => products.length >= capacity;

  ShoppingBag withProducts(List<String> p) =>
      ShoppingBag(bagId: bagId, category: category, products: p, capacity: capacity);

  Map<String, Object?> toJson() => {'id': bagId, 'cat': category.name, 'p': products, 'cap': capacity};
  static ShoppingBag fromJson(Map<String, Object?> j) => ShoppingBag(
        bagId: j['id'].toString(),
        category: enumByName(BagGroup.values, j['cat'], BagGroup.home),
        products: stringList(j['p']),
        capacity: (j['cap'] as num?)?.toInt() ?? bagCapacity,
      );
}

class BaggingState {
  const BaggingState({this.bags = const [], this.units = const [], this.handedOver = false});
  final List<ShoppingBag> bags;

  /// Every paid unit (unitId, productId).
  final List<CheckoutUnit> units;
  final bool handedOver;

  Set<String> get baggedUnitIds => {for (final b in bags) ...b.products};
  List<CheckoutUnit> get unpacked => units.where((u) => !baggedUnitIds.contains(u.unitId)).toList();
  bool get allBagged => units.isNotEmpty && unpacked.isEmpty;

  String? productOf(String unitId) {
    for (final u in units) {
      if (u.unitId == unitId) return u.productId;
    }
    return null;
  }

  BaggingState copyWith({List<ShoppingBag>? bags, bool? handedOver}) =>
      BaggingState(bags: bags ?? this.bags, units: units, handedOver: handedOver ?? this.handedOver);

  Map<String, Object?> toJson() => {
        'bags': [for (final b in bags) b.toJson()],
        'units': [for (final u in units) u.toJson()],
        'h': handedOver,
      };

  static BaggingState fromJson(Map<String, Object?> j) => BaggingState(
        bags: [for (final b in (j['bags'] as List? ?? const [])) ShoppingBag.fromJson((b as Map).cast<String, Object?>())],
        units: [for (final u in (j['units'] as List? ?? const [])) CheckoutUnit.fromJson((u as Map).cast<String, Object?>())],
        handedOver: j['h'] == true,
      );
}

enum BagOutcome { placed, wrongBag, heavyOnFragile, bagFull, alreadyBagged, notFound, removed, handedOver, notReady }

class BagResult {
  const BagResult(this.state, this.outcome);
  final BaggingState state;
  final BagOutcome outcome;
}

/// Grocery packing rules (docs/BAGGING_SYSTEM.md).
class BaggingService {
  const BaggingService(this.catalog);
  final ProductCatalogService catalog;

  BaggingState start(List<CheckoutUnit> units) {
    final counts = <BagGroup, int>{};
    for (final u in units) {
      final g = catalog[u.productId].bagGroup;
      counts[g] = (counts[g] ?? 0) + 1;
    }
    final bags = <ShoppingBag>[];
    for (final g in BagGroup.values) {
      final n = counts[g] ?? 0;
      for (var i = 0; i < (n / bagCapacity).ceil(); i++) {
        bags.add(ShoppingBag(bagId: '${g.name}_$i', category: g));
      }
    }
    return BaggingState(bags: bags, units: units);
  }

  BagResult place(BaggingState s, String unitId, String bagId, {required bool explorer}) {
    if (s.handedOver) return BagResult(s, BagOutcome.alreadyBagged);
    final pid = s.productOf(unitId);
    if (pid == null) return BagResult(s, BagOutcome.notFound);
    if (s.baggedUnitIds.contains(unitId)) return BagResult(s, BagOutcome.alreadyBagged);
    final i = s.bags.indexWhere((b) => b.bagId == bagId);
    if (i < 0) return BagResult(s, BagOutcome.notFound);
    final bag = s.bags[i];
    final product = catalog[pid];
    if (product.bagGroup != bag.category) return BagResult(s, BagOutcome.wrongBag);
    if (bag.isFull) return BagResult(s, BagOutcome.bagFull);
    if (explorer && product.heavy && bag.products.any((u) => catalog[s.productOf(u)!].fragile)) {
      return BagResult(s, BagOutcome.heavyOnFragile);
    }
    final bags = List.of(s.bags)..[i] = bag.withProducts([...bag.products, unitId]);
    return BagResult(s.copyWith(bags: bags), BagOutcome.placed);
  }

  /// Takes a unit back out of its bag (lets the child fix heavy/fragile order).
  BagResult unbag(BaggingState s, String unitId) {
    if (s.handedOver) return BagResult(s, BagOutcome.alreadyBagged);
    final bags = [
      for (final b in s.bags) b.products.contains(unitId) ? b.withProducts(b.products.where((u) => u != unitId).toList()) : b,
    ];
    final changed = s.bags.any((b) => b.products.contains(unitId));
    return BagResult(s.copyWith(bags: bags), changed ? BagOutcome.removed : BagOutcome.notFound);
  }

  /// The right bag for a unit with room left (used for hints and "Help me").
  String? suggestBag(BaggingState s, String unitId) {
    final pid = s.productOf(unitId);
    if (pid == null) return null;
    final g = catalog[pid].bagGroup;
    for (final b in s.bags) {
      if (b.category == g && !b.isFull) return b.bagId;
    }
    return null;
  }

  /// "Help me": packs everything heavy-first, fragile-last.
  BaggingState autoPack(BaggingState s) {
    int weight(CheckoutUnit u) {
      final p = catalog[u.productId];
      return p.heavy ? 0 : (p.fragile ? 2 : 1);
    }

    final pending = s.unpacked..sort((a, b) => weight(a).compareTo(weight(b)));
    var cur = s;
    for (final u in pending) {
      final bag = suggestBag(cur, u.unitId);
      if (bag == null) continue;
      cur = place(cur, u.unitId, bag, explorer: false).state;
    }
    return cur;
  }

  BagResult handOver(BaggingState s) {
    if (s.handedOver) return BagResult(s, BagOutcome.handedOver);
    if (!s.allBagged) return BagResult(s, BagOutcome.notReady);
    return BagResult(s.copyWith(handedOver: true), BagOutcome.handedOver);
  }

  static String bagTitle(BagGroup g) => switch (g) {
        BagGroup.fresh => 'FRESH',
        BagGroup.bakerySnacks => 'BAKERY & SNACKS',
        BagGroup.cold => 'COLD',
        BagGroup.home => 'HOME & MORE',
      };
}
