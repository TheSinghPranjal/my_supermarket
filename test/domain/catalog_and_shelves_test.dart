import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/products/domain/entities/product_definition.dart';
import 'package:my_supermarket/features/shelves/domain/services/shelf_inventory_service.dart';
import 'package:my_supermarket/features/warehouse/domain/warehouse.dart';

import '../helpers.dart';

void main() {
  final cat = services.catalog;
  const inv = ShelfInventoryService();
  const restock = ShelfRestockService();
  final shelves = services.layout.shelves;

  group('Product catalogue', () {
    test('loads 80+ products and validates cleanly', () {
      expect(cat.products.length, greaterThanOrEqualTo(80));
      expect(cat.validate(), isEmpty);
    });
    test('lookups by id, barcode and category', () {
      final apple = cat['apple'];
      expect(apple.category, ProductCategory.fruit);
      expect(cat.byBarcode(apple.barcodeId)!.productId, 'apple');
      expect(cat.byCategory(ProductCategory.dairy).map((p) => p.productId), contains('milk'));
      expect(apple.assetPath, 'products/fruit/apple');
    });
    test('rejects invalid products', () {
      expect(cat.byId('unicorn'), isNull);
      expect(() => cat['unicorn'], throwsArgumentError);
    });
    test('every product has a home shelf slot and art recipe', () {
      for (final p in cat.products) {
        final shelf = shelves[p.defaultShelfId];
        expect(shelf, isNotNull, reason: p.productId);
        expect(shelf!.slotIndexOf(p.productId), greaterThanOrEqualTo(0));
        expect(ArtShape.values, contains(p.art.shape));
      }
    });
    test('every department has shelves; stock starts full', () {
      for (final d in services.departments.departments) {
        expect(d.shelfIds, isNotEmpty);
      }
      expect(shelves.values.every((s) => !s.needsRestock), isTrue);
    });
  });

  group('Shelf inventory', () {
    final milk = cat['milk'];
    final shelfId = milk.defaultShelfId;
    final idx = shelves[shelfId]!.slotIndexOf('milk');

    test('take decreases stock and never goes negative', () {
      var s = shelves;
      for (var i = 0; i < 6; i++) {
        final r = inv.take(s, shelfId, idx);
        expect(r.ok, isTrue);
        s = r.shelves;
      }
      expect(s[shelfId]!.shelfSlots[idx].quantity, 0);
      final r = inv.take(s, shelfId, idx);
      expect(r.outcome, ShelfOutcome.emptySlot);
      expect(r.shelves[shelfId]!.shelfSlots[idx].quantity, 0);
      expect(s[shelfId]!.needsRestock, isTrue);
    });

    test('restock moves backroom stock to the right slot', () {
      final drained = inv.drain(shelves, shelfId, leave: 0);
      const wh = WarehouseState(stock: {'milk': 2});
      final r = restock.restock(drained, wh, shelfId, idx, milk);
      expect(r.ok, isTrue);
      expect(r.shelves[shelfId]!.shelfSlots[idx].quantity, 1);
      expect(r.warehouse!.stock['milk'], 1);
    });

    test('rejects wrong shelf, wrong slot, full slot and empty backroom', () {
      final drained = inv.drain(shelves, shelfId, leave: 0);
      const wh = WarehouseState(stock: {'milk': 1, 'soap': 3});
      expect(restock.restock(drained, wh, shelfId, idx, cat['soap']).outcome, ShelfOutcome.wrongShelf);
      final otherIdx = idx == 0 ? 1 : 0;
      expect(restock.restock(drained, wh, shelfId, otherIdx, milk).outcome, ShelfOutcome.wrongSlot);
      expect(restock.restock(shelves, wh, shelfId, idx, milk).outcome, ShelfOutcome.slotFull);
      expect(restock.restock(drained, const WarehouseState(), shelfId, idx, milk).outcome,
          ShelfOutcome.noBackroomStock);
    });

    test('returned items overflow into the backroom', () {
      final r = inv.returnItem(shelves, const WarehouseState(), milk);
      expect(r.shelves[shelfId]!.shelfSlots[idx].quantity, 6);
      expect(r.warehouse!.stock['milk'], 1);
    });
  });

  group('Warehouse', () {
    const wm = WarehouseManager();
    test('delivery packs boxes by category, unload then open adds stock', () {
      var w = wm.scheduleDelivery(const WarehouseState(), {'apple': 8, 'milk': 3}, cat);
      expect(w.truck, TruckState.arrived);
      expect(w.boxes.length, 3); // 6 + 2 apples, 3 milk
      expect(wm.unloadBox(w, w.boxes.first.boxId).outcome, WarehouseOutcome.wrongState); // door closed
      w = wm.openTruckDoor(w);
      for (final b in w.boxes) {
        expect(wm.openBox(w, b.boxId).outcome, WarehouseOutcome.wrongState); // not unloaded yet
        w = wm.unloadBox(w, b.boxId).warehouse;
      }
      for (final b in w.boxes) {
        w = wm.openBox(w, b.boxId).warehouse;
      }
      expect(w.stock['apple'], 8);
      expect(w.stock['milk'], 3);
      expect(wm.allOpened(w), isTrue);
      expect(w.truck, TruckState.away);
    });
    test('take never goes below zero', () {
      expect(wm.take(const WarehouseState(), 'apple').outcome, WarehouseOutcome.empty);
    });
  });
}
