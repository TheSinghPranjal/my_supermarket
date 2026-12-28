import '../entities/product_definition.dart';

/// Read-only access to every product definition.
class ProductCatalogService {
  ProductCatalogService(List<ProductDefinition> products)
      : products = List.unmodifiable(products),
        _byId = {for (final p in products) p.productId: p},
        _byBarcode = {for (final p in products) p.barcodeId: p};

  final List<ProductDefinition> products;
  final Map<String, ProductDefinition> _byId;
  final Map<String, ProductDefinition> _byBarcode;

  ProductDefinition? byId(String id) => _byId[id];

  /// Lookup for ids that come from missions, shelves and saves. Validation
  /// and save sanitising guarantee these ids exist.
  ProductDefinition operator [](String id) {
    final p = _byId[id];
    if (p == null) throw ArgumentError('Unknown product "$id"');
    return p;
  }

  ProductDefinition? byBarcode(String code) => _byBarcode[code];
  bool exists(String id) => _byId.containsKey(id);

  List<ProductDefinition> byCategory(ProductCategory c) =>
      products.where((p) => p.category == c).toList();

  /// Returns a list of human-readable problems (empty = valid).
  List<String> validate() {
    final issues = <String>[];
    final ids = <String>{}, codes = <String>{};
    for (final p in products) {
      if (!ids.add(p.productId)) issues.add('Duplicate id ${p.productId}');
      if (!codes.add(p.barcodeId)) issues.add('Duplicate barcode ${p.barcodeId}');
      if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(p.productId)) {
        issues.add('Bad id format ${p.productId}');
      }
      if (p.priceValue < 1 || p.priceValue > 9) {
        issues.add('Price out of range for ${p.productId}');
      }
      if (p.weightable && p.unitWeightGrams <= 0) {
        issues.add('Weightable ${p.productId} has no weight');
      }
      if (p.defaultShelfId.isEmpty) issues.add('${p.productId} has no shelf');
      if (p.name.trim().isEmpty) issues.add('${p.productId} has no name');
    }
    return issues;
  }
}
