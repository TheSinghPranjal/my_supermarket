import '../../departments/data/departments_data.dart';
import '../../departments/domain/department.dart';
import '../../products/data/product_catalog_data.dart';
import '../../products/domain/entities/product_definition.dart';
import '../domain/entities/shelf.dart';

const baseSlotCapacity = 6;
const maxSlotsPerShelf = 5;

/// The generated store layout: departments with shelf ids, shelves with slot
/// planograms, and products with their home shelf. Nothing about product
/// placement is hard-coded in widgets.
class StoreLayout {
  StoreLayout._(this.departments, this.shelves, this.products);

  final List<Department> departments;
  final Map<String, Shelf> shelves;
  final List<ProductDefinition> products;

  factory StoreLayout.generate({
    List<Department> departments = rawDepartments,
    List<ProductDefinition>? products,
  }) {
    final raw = products ?? rawProductCatalog;
    final shelves = <String, Shelf>{};
    final depts = <Department>[];
    final homed = <String, ProductDefinition>{};
    for (final d in departments) {
      final items = raw.where((p) => d.productCategories.contains(p.category)).toList();
      final shelfCount = items.length <= 2
          ? 1
          : (items.length / maxSlotsPerShelf).ceil().clamp(2, 99);
      final perShelf = (items.length / shelfCount).ceil();
      final ids = <String>[];
      for (var s = 0; s < shelfCount; s++) {
        final chunk = items.skip(s * perShelf).take(perShelf).toList();
        if (chunk.isEmpty) continue;
        final shelfId = '${d.departmentId}_${s + 1}';
        ids.add(shelfId);
        shelves[shelfId] = Shelf(
          shelfId: shelfId,
          departmentId: d.departmentId,
          shelfCapacity: baseSlotCapacity,
          allowedCategories: d.productCategories,
          shelfSlots: [
            for (var i = 0; i < chunk.length; i++)
              ShelfSlot(
                slotId: '${shelfId}_$i',
                productId: chunk[i].productId,
                quantity: baseSlotCapacity,
                position: i,
              ),
          ],
        );
        for (final p in chunk) {
          homed[p.productId] = p.withShelf(shelfId, d.unlockAfterMission);
        }
      }
      depts.add(d.withShelves(ids));
    }
    final orderedProducts = [
      for (final p in raw)
        if (homed[p.productId] != null) homed[p.productId]!,
    ];
    return StoreLayout._(List.unmodifiable(depts), Map.unmodifiable(shelves),
        List.unmodifiable(orderedProducts));
  }
}
