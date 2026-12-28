import '../../../core/utilities/json.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../trolley/domain/trolley.dart';

class WeighLabel {
  const WeighLabel(this.productId, this.units, this.grams);
  final String productId;
  final int units;
  final int grams;
  Map<String, Object?> toJson() => {'p': productId, 'u': units, 'g': grams};
  static WeighLabel fromJson(Map<String, Object?> j) =>
      WeighLabel(j['p'].toString(), (j['u'] as num).toInt(), (j['g'] as num).toInt());
}

class WeighingState {
  const WeighingState({this.onScale = const {}, this.weighed = const {}, this.labels = const []});

  /// Units currently sitting on the scale plate.
  final Map<String, int> onScale;

  /// Product id → recorded grams.
  final Map<String, int> weighed;
  final List<WeighLabel> labels;

  WeighingState copyWith({Map<String, int>? onScale, Map<String, int>? weighed, List<WeighLabel>? labels}) =>
      WeighingState(onScale: onScale ?? this.onScale, weighed: weighed ?? this.weighed, labels: labels ?? this.labels);

  Map<String, Object?> toJson() =>
      {'on': onScale, 'w': weighed, 'l': [for (final l in labels) l.toJson()]};

  static WeighingState fromJson(Map<String, Object?> j) => WeighingState(
        onScale: intMap(j['on']),
        weighed: intMap(j['w']),
        labels: [
          for (final l in (j['l'] as List? ?? const []))
            WeighLabel.fromJson((l as Map).cast<String, Object?>()),
        ],
      );
}

enum WeighOutcome { placed, removed, weighed, notEnough, tooMany, notWeighable, alreadyWeighed, nothing }

class WeighResult {
  const WeighResult(this.state, this.outcome, {this.grams = 0});
  final WeighingState state;
  final WeighOutcome outcome;
  final int grams;
}

/// Deterministic produce scale. A product's weight = units × unitWeight.
class ProduceScaleService {
  const ProduceScaleService(this.catalog);
  final ProductCatalogService catalog;

  /// Weightable products in the trolley, in trolley order.
  List<String> itemsToWeigh(ShoppingTrolley t) =>
      [for (final id in t.order) if (catalog[id].weightable) id];

  int targetUnits(ShoppingTrolley t, String productId) => t.quantityOf(productId);
  int gramsFor(String productId, int units) => catalog[productId].unitWeightGrams * units;

  int currentGrams(WeighingState s) =>
      s.onScale.entries.fold(0, (a, e) => a + gramsFor(e.key, e.value));

  WeighResult place(WeighingState s, ShoppingTrolley t, String productId) {
    final p = catalog.byId(productId);
    if (p == null || !p.weightable) return WeighResult(s, WeighOutcome.notWeighable);
    if (s.weighed.containsKey(productId)) return WeighResult(s, WeighOutcome.alreadyWeighed);
    final on = s.onScale[productId] ?? 0;
    if (on >= t.quantityOf(productId)) return WeighResult(s, WeighOutcome.tooMany);
    return WeighResult(s.copyWith(onScale: bump(s.onScale, productId, 1)), WeighOutcome.placed);
  }

  WeighResult takeOff(WeighingState s, String productId) {
    if ((s.onScale[productId] ?? 0) <= 0) return WeighResult(s, WeighOutcome.nothing);
    return WeighResult(s.copyWith(onScale: bump(s.onScale, productId, -1)), WeighOutcome.removed);
  }

  /// Press the weigh button: needs exactly the trolley quantity on the plate
  /// and only one kind of produce.
  WeighResult weigh(WeighingState s, ShoppingTrolley t) {
    if (s.onScale.isEmpty) return WeighResult(s, WeighOutcome.nothing);
    if (s.onScale.length > 1) return WeighResult(s, WeighOutcome.tooMany);
    final id = s.onScale.keys.single;
    final units = s.onScale[id]!;
    final target = t.quantityOf(id);
    if (units < target) return WeighResult(s, WeighOutcome.notEnough);
    if (units > target) return WeighResult(s, WeighOutcome.tooMany);
    final grams = gramsFor(id, units);
    return WeighResult(
      s.copyWith(
        onScale: const {},
        weighed: {...s.weighed, id: grams},
        labels: [...s.labels, WeighLabel(id, units, grams)],
      ),
      WeighOutcome.weighed,
      grams: grams,
    );
  }

  /// Helper for juniors / "Help me": weighs every remaining item.
  WeighingState weighAll(WeighingState s, ShoppingTrolley t) {
    var cur = s.copyWith(onScale: const {});
    for (final id in itemsToWeigh(t)) {
      if (cur.weighed.containsKey(id)) continue;
      final g = gramsFor(id, t.quantityOf(id));
      cur = cur.copyWith(
          weighed: {...cur.weighed, id: g},
          labels: [...cur.labels, WeighLabel(id, t.quantityOf(id), g)]);
    }
    return cur;
  }

  bool allWeighed(WeighingState s, ShoppingTrolley t) =>
      itemsToWeigh(t).every(s.weighed.containsKey);

  /// "450 g" or "1.2 kg" for Explorer mode.
  static String format(int grams) {
    if (grams < 1000) return '$grams g';
    final kg = grams / 1000;
    final txt = kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
    return '$txt kg';
  }

  /// -1 lighter, 0 same, 1 heavier.
  int compare(String a, int unitsA, String b, int unitsB) =>
      gramsFor(a, unitsA).compareTo(gramsFor(b, unitsB));
}
