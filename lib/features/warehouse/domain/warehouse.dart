import '../../../core/utilities/json.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/domain/services/product_catalog_service.dart';

enum BoxState { inTruck, stored, opened }

enum TruckState { away, arrived, doorOpen }

class DeliveryBox {
  const DeliveryBox({
    required this.boxId,
    required this.category,
    required this.contents,
    this.state = BoxState.inTruck,
  });

  final String boxId;
  final ProductCategory category;
  final Map<String, int> contents;
  final BoxState state;

  int get units => contents.values.fold(0, (a, b) => a + b);

  DeliveryBox withState(BoxState s) =>
      DeliveryBox(boxId: boxId, category: category, contents: contents, state: s);

  Map<String, Object?> toJson() =>
      {'id': boxId, 'cat': category.name, 'c': contents, 's': state.name};

  static DeliveryBox fromJson(Map<String, Object?> j) => DeliveryBox(
        boxId: j['id'].toString(),
        category: enumByName(ProductCategory.values, j['cat'], ProductCategory.fruit),
        contents: intMap(j['c']),
        state: enumByName(BoxState.values, j['s'], BoxState.inTruck),
      );
}

class WarehouseState {
  const WarehouseState({
    this.stock = const {},
    this.boxes = const [],
    this.truck = TruckState.away,
    this.deliveryCounter = 0,
  });

  /// Backroom units per product id.
  final Map<String, int> stock;
  final List<DeliveryBox> boxes;
  final TruckState truck;
  final int deliveryCounter;

  int get backroomUnits => stock.values.fold(0, (a, b) => a + b);
  bool get hasPendingDelivery => boxes.any((b) => b.state != BoxState.opened);

  WarehouseState copyWith({
    Map<String, int>? stock,
    List<DeliveryBox>? boxes,
    TruckState? truck,
    int? deliveryCounter,
  }) =>
      WarehouseState(
        stock: stock ?? this.stock,
        boxes: boxes ?? this.boxes,
        truck: truck ?? this.truck,
        deliveryCounter: deliveryCounter ?? this.deliveryCounter,
      );

  WarehouseState addStock(String productId, int delta) =>
      copyWith(stock: bump(stock, productId, delta));

  Map<String, Object?> toJson() => {
        'stock': stock,
        'boxes': [for (final b in boxes) b.toJson()],
        'truck': truck.name,
        'n': deliveryCounter,
      };

  static WarehouseState fromJson(Map<String, Object?> j, ProductCatalogService catalog) {
    final stock = intMap(j['stock'])..removeWhere((k, v) => !catalog.exists(k) || v <= 0);
    final boxes = [
      for (final b in (j['boxes'] as List? ?? const []))
        if (b is Map) DeliveryBox.fromJson(b.cast<String, Object?>()),
    ]..removeWhere((b) => b.contents.keys.any((k) => !catalog.exists(k)));
    return WarehouseState(
      stock: stock,
      boxes: boxes,
      truck: enumByName(TruckState.values, j['truck'], TruckState.away),
      deliveryCounter: (j['n'] as num?)?.toInt() ?? 0,
    );
  }
}

enum WarehouseOutcome { ok, notFound, wrongState, empty }

class WarehouseResult {
  const WarehouseResult(this.warehouse, this.outcome, {this.opened = const {}});
  final WarehouseState warehouse;
  final WarehouseOutcome outcome;
  final Map<String, int> opened;
  bool get ok => outcome == WarehouseOutcome.ok;
}

/// Delivery truck, boxes and the backroom.
class WarehouseManager {
  const WarehouseManager();

  /// Packs [contents] into boxes by category ([boxSize] units each) and
  /// schedules the truck. Previously opened boxes are cleared away.
  WarehouseState scheduleDelivery(WarehouseState w, Map<String, int> contents,
      ProductCatalogService catalog, {int boxSize = 6}) {
    final byCat = <ProductCategory, List<MapEntry<String, int>>>{};
    for (final e in contents.entries) {
      if (e.value <= 0) continue;
      byCat.putIfAbsent(catalog[e.key].category, () => []).add(e);
    }
    var n = w.deliveryCounter;
    final boxes = <DeliveryBox>[
      for (final b in w.boxes)
        if (b.state != BoxState.opened) b,
    ];
    for (final entry in byCat.entries) {
      var current = <String, int>{};
      var count = 0;
      void flush() {
        if (current.isEmpty) return;
        boxes.add(DeliveryBox(boxId: 'box${++n}', category: entry.key, contents: current));
        current = {};
        count = 0;
      }

      for (final item in entry.value) {
        var left = item.value;
        while (left > 0) {
          final take = (boxSize - count).clamp(0, left);
          if (take == 0) {
            flush();
            continue;
          }
          current = bump(current, item.key, take);
          count += take;
          left -= take;
          if (count >= boxSize) flush();
        }
      }
      flush();
    }
    return w.copyWith(boxes: boxes, truck: TruckState.arrived, deliveryCounter: n);
  }

  WarehouseState openTruckDoor(WarehouseState w) =>
      w.truck == TruckState.away ? w : w.copyWith(truck: TruckState.doorOpen);

  /// Truck → storage rack.
  WarehouseResult unloadBox(WarehouseState w, String boxId) {
    final i = w.boxes.indexWhere((b) => b.boxId == boxId);
    if (i < 0) return WarehouseResult(w, WarehouseOutcome.notFound);
    if (w.boxes[i].state != BoxState.inTruck || w.truck != TruckState.doorOpen) {
      return WarehouseResult(w, WarehouseOutcome.wrongState);
    }
    final boxes = List.of(w.boxes)..[i] = w.boxes[i].withState(BoxState.stored);
    return WarehouseResult(w.copyWith(boxes: boxes), WarehouseOutcome.ok);
  }

  /// Opening a stored box moves its contents into backroom stock.
  WarehouseResult openBox(WarehouseState w, String boxId) {
    final i = w.boxes.indexWhere((b) => b.boxId == boxId);
    if (i < 0) return WarehouseResult(w, WarehouseOutcome.notFound);
    final box = w.boxes[i];
    if (box.state != BoxState.stored) return WarehouseResult(w, WarehouseOutcome.wrongState);
    var stock = w.stock;
    for (final e in box.contents.entries) {
      stock = bump(stock, e.key, e.value);
    }
    final boxes = List.of(w.boxes)..[i] = box.withState(BoxState.opened);
    final allDone = boxes.every((b) => b.state == BoxState.opened);
    return WarehouseResult(
      w.copyWith(stock: stock, boxes: boxes, truck: allDone ? TruckState.away : w.truck),
      WarehouseOutcome.ok,
      opened: box.contents,
    );
  }

  bool allUnloaded(WarehouseState w) => w.boxes.every((b) => b.state != BoxState.inTruck);
  bool allOpened(WarehouseState w) => w.boxes.every((b) => b.state == BoxState.opened);

  /// Takes one unit from the backroom.
  WarehouseResult take(WarehouseState w, String productId) {
    if ((w.stock[productId] ?? 0) <= 0) return WarehouseResult(w, WarehouseOutcome.empty);
    return WarehouseResult(w.addStock(productId, -1), WarehouseOutcome.ok);
  }

  /// Clears opened boxes from the floor.
  WarehouseState tidy(WarehouseState w) =>
      w.copyWith(boxes: w.boxes.where((b) => b.state != BoxState.opened).toList());
}
