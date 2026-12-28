import '../../../core/utilities/json.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../trolley/domain/trolley.dart';

/// One physical item on the conveyor belt.
class CheckoutUnit {
  const CheckoutUnit(this.unitId, this.productId, {this.scanned = false});
  final String unitId;
  final String productId;
  final bool scanned;
  CheckoutUnit markScanned() => CheckoutUnit(unitId, productId, scanned: true);
  Map<String, Object?> toJson() => {'u': unitId, 'p': productId, 's': scanned};
  static CheckoutUnit fromJson(Map<String, Object?> j) =>
      CheckoutUnit(j['u'].toString(), j['p'].toString(), scanned: j['s'] == true);
}

class ReceiptLine {
  const ReceiptLine(this.productId, this.quantity, this.unitPrice, {this.grams});
  final String productId;
  final int quantity;
  final int unitPrice;
  final int? grams;
  int get lineTotal => quantity * unitPrice;
}

enum PaymentState { pending, paid }

class CheckoutSession {
  const CheckoutSession({
    required this.checkoutId,
    required this.shoppingSessionId,
    required this.units,
    this.weighedItems = const {},
    this.requireWeighing = false,
    this.paymentState = PaymentState.pending,
    this.scanOrder = const [],
  });

  final String checkoutId;
  final String shoppingSessionId;
  final List<CheckoutUnit> units;
  final Map<String, int> weighedItems;
  final bool requireWeighing;
  final PaymentState paymentState;

  /// Unit ids in the order they were scanned (receipt order).
  final List<String> scanOrder;

  List<CheckoutUnit> get scannedItems => units.where((u) => u.scanned).toList();
  List<CheckoutUnit> get unscanned => units.where((u) => !u.scanned).toList();
  bool get allScanned => units.isNotEmpty && units.every((u) => u.scanned);

  int subtotal(ProductCatalogService catalog) =>
      scannedItems.fold(0, (a, u) => a + catalog[u.productId].priceValue);

  /// Receipt grouped by product in first-scanned order.
  List<ReceiptLine> receipt(ProductCatalogService catalog) {
    final counts = <String, int>{};
    final byUnit = {for (final u in units) u.unitId: u};
    for (final id in scanOrder) {
      final u = byUnit[id];
      if (u == null || !u.scanned) continue;
      counts[u.productId] = (counts[u.productId] ?? 0) + 1;
    }
    return [
      for (final e in counts.entries)
        ReceiptLine(e.key, e.value, catalog[e.key].priceValue, grams: weighedItems[e.key]),
    ];
  }

  CheckoutSession copyWith({List<CheckoutUnit>? units, PaymentState? paymentState, List<String>? scanOrder}) =>
      CheckoutSession(
        checkoutId: checkoutId,
        shoppingSessionId: shoppingSessionId,
        units: units ?? this.units,
        weighedItems: weighedItems,
        requireWeighing: requireWeighing,
        paymentState: paymentState ?? this.paymentState,
        scanOrder: scanOrder ?? this.scanOrder,
      );

  Map<String, Object?> toJson() => {
        'id': checkoutId,
        'sid': shoppingSessionId,
        'units': [for (final u in units) u.toJson()],
        'w': weighedItems,
        'rw': requireWeighing,
        'pay': paymentState.name,
        'so': scanOrder,
      };

  static CheckoutSession fromJson(Map<String, Object?> j) => CheckoutSession(
        checkoutId: j['id'].toString(),
        shoppingSessionId: j['sid'].toString(),
        units: [
          for (final u in (j['units'] as List? ?? const []))
            CheckoutUnit.fromJson((u as Map).cast<String, Object?>()),
        ],
        weighedItems: intMap(j['w']),
        requireWeighing: j['rw'] == true,
        paymentState: enumByName(PaymentState.values, j['pay'], PaymentState.pending),
        scanOrder: stringList(j['so']),
      );
}

/// Simulated barcode reader: resolves a product's configured barcode id.
class BarcodeScannerService {
  const BarcodeScannerService(this.catalog);
  final ProductCatalogService catalog;
  ProductDefinition? scan(String barcodeId) => catalog.byBarcode(barcodeId);
}

enum ScanOutcome { scanned, duplicate, invalid, needsWeighing, wrongProduct }

class ScanResult {
  const ScanResult(this.checkout, this.outcome, {this.product});
  final CheckoutSession checkout;
  final ScanOutcome outcome;
  final ProductDefinition? product;
}

class CheckoutService {
  const CheckoutService(this.catalog, this.scanner);
  final ProductCatalogService catalog;
  final BarcodeScannerService scanner;

  /// Unloads the trolley onto the belt: one unit per physical item.
  CheckoutSession start(String checkoutId, String sessionId, ShoppingTrolley trolley,
      {Map<String, int> weighed = const {}, bool requireWeighing = false}) {
    final units = <CheckoutUnit>[];
    for (final id in trolley.order) {
      for (var k = 0; k < trolley.quantityOf(id); k++) {
        units.add(CheckoutUnit('$id#$k', id));
      }
    }
    return CheckoutSession(
      checkoutId: checkoutId,
      shoppingSessionId: sessionId,
      units: units,
      weighedItems: weighed,
      requireWeighing: requireWeighing,
    );
  }

  /// Passes [unitId] over the scanner. The scanner reads the unit's product
  /// barcode; a duplicate never charges twice.
  ScanResult scanUnit(CheckoutSession c, String unitId) {
    final i = c.units.indexWhere((u) => u.unitId == unitId);
    if (i < 0) return ScanResult(c, ScanOutcome.invalid);
    final unit = c.units[i];
    final def = catalog.byId(unit.productId);
    if (def == null) return ScanResult(c, ScanOutcome.invalid);
    final read = scanner.scan(def.barcodeId);
    if (read == null) return ScanResult(c, ScanOutcome.invalid);
    if (read.productId != unit.productId) return ScanResult(c, ScanOutcome.wrongProduct);
    if (unit.scanned) return ScanResult(c, ScanOutcome.duplicate, product: read);
    if (c.requireWeighing && read.weightable && !c.weighedItems.containsKey(read.productId)) {
      return ScanResult(c, ScanOutcome.needsWeighing, product: read);
    }
    final units = List.of(c.units)..[i] = unit.markScanned();
    return ScanResult(c.copyWith(units: units, scanOrder: [...c.scanOrder, unitId]), ScanOutcome.scanned,
        product: read);
  }

  String? nextUnscanned(CheckoutSession c) {
    for (final u in c.units) {
      if (!u.scanned) return u.unitId;
    }
    return null;
  }
}

enum CheckoutIssue { nothingToScan, unscannedItems, quantityMismatch, notWeighed, totalMismatch, notPaid, notBagged }

/// The gate before payment and before handing over the bags.
class CheckoutValidator {
  const CheckoutValidator(this.catalog);
  final ProductCatalogService catalog;

  List<CheckoutIssue> validateForPayment(CheckoutSession c, ShoppingTrolley trolley) {
    final issues = <CheckoutIssue>[];
    if (c.units.isEmpty) issues.add(CheckoutIssue.nothingToScan);
    if (!c.allScanned) issues.add(CheckoutIssue.unscannedItems);
    final counts = <String, int>{};
    for (final u in c.scannedItems) {
      counts[u.productId] = (counts[u.productId] ?? 0) + 1;
    }
    final trolleyCounts = trolley.collectedProducts;
    final sameKeys = counts.length == trolleyCounts.length &&
        counts.entries.every((e) => trolleyCounts[e.key] == e.value);
    if (c.allScanned && !sameKeys) issues.add(CheckoutIssue.quantityMismatch);
    if (c.requireWeighing) {
      for (final id in trolleyCounts.keys) {
        if (catalog[id].weightable && !c.weighedItems.containsKey(id)) {
          issues.add(CheckoutIssue.notWeighed);
          break;
        }
      }
    }
    final expected = trolleyCounts.entries.fold(0, (a, e) => a + catalog[e.key].priceValue * e.value);
    if (c.allScanned && c.subtotal(catalog) != expected) issues.add(CheckoutIssue.totalMismatch);
    return issues;
  }

  List<CheckoutIssue> validateForCompletion({required bool paid, required bool allBagged}) => [
        if (!paid) CheckoutIssue.notPaid,
        if (!allBagged) CheckoutIssue.notBagged,
      ];
}
