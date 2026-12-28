import 'package:flutter/painting.dart' show Color;

enum ProductCategory {
  fruit,
  vegetable,
  bakery,
  dairy,
  beverage,
  snack,
  pantry,
  frozen,
  toy,
  stationery,
  party,
  household,
}

enum StorageType { ambient, chilled, frozen }

/// The four checkout bags (docs/BAGGING_SYSTEM.md).
enum BagGroup { fresh, bakerySnacks, cold, home }

extension ProductCategoryX on ProductCategory {
  BagGroup get bagGroup => switch (this) {
        ProductCategory.fruit || ProductCategory.vegetable => BagGroup.fresh,
        ProductCategory.bakery || ProductCategory.snack => BagGroup.bakerySnacks,
        ProductCategory.dairy ||
        ProductCategory.frozen ||
        ProductCategory.beverage =>
          BagGroup.cold,
        _ => BagGroup.home,
      };

  String get label => switch (this) {
        ProductCategory.fruit => 'Fruit',
        ProductCategory.vegetable => 'Vegetables',
        ProductCategory.bakery => 'Bakery',
        ProductCategory.dairy => 'Dairy',
        ProductCategory.beverage => 'Drinks',
        ProductCategory.snack => 'Snacks',
        ProductCategory.pantry => 'Pantry',
        ProductCategory.frozen => 'Frozen',
        ProductCategory.toy => 'Toys',
        ProductCategory.stationery => 'School',
        ProductCategory.party => 'Party',
        ProductCategory.household => 'Household',
      };
}

/// Drawing recipe shapes understood by `ProductArt`.
enum ArtShape {
  apple, orange, banana, mango, grapes, watermelon, strawberry,
  carrot, tomato, potato, onion, cabbage, capsicum, cucumber, pumpkin,
  loaf, buns, croissant, muffin, cookies, donut, cupcake, cake,
  carton, bottle, jar, tub, block, wedge, box, sack, canister,
  chocolate, candy, jelly, cerealBar, chips,
  tube, toothbrush, soap, towel, spray, brush, tissues,
  teddy, car, doll, blocks, puzzle, crayons, book, pencils, notebook, eraser,
  schoolbag, balloons, candles, banner, icecream, pizza, frozenBag,
}

/// Visual recipe for a product: shape + palette + short package label.
class ProductArtSpec {
  const ProductArtSpec(this.shape, this.primary,
      {this.secondary, this.accent, this.label});
  final ArtShape shape;
  final Color primary;
  final Color? secondary;
  final Color? accent;
  final String? label;
}

/// One product identity used through the whole lifecycle
/// (delivery → warehouse → shelf → trolley → checkout → bag → customer).
class ProductDefinition {
  const ProductDefinition({
    required this.productId,
    required this.name,
    required this.category,
    required this.subcategory,
    required this.barcodeId,
    required this.priceValue,
    required this.art,
    this.packageVariant = 'standard',
    this.weightable = false,
    this.unitWeightGrams = 0,
    this.storageType = StorageType.ambient,
    this.defaultShelfId = '',
    this.unlockLevel = 0,
    this.heavy = false,
    this.fragile = false,
    this.plural,
  });

  final String productId;
  final String name;
  final String? plural;
  final ProductCategory category;
  final String subcategory;
  final String barcodeId;
  final int priceValue;
  final ProductArtSpec art;
  final String packageVariant;
  final bool weightable;
  final int unitWeightGrams;
  final StorageType storageType;
  final String defaultShelfId;
  final int unlockLevel;
  final bool heavy;
  final bool fragile;

  String get assetPath => 'products/${category.name}/$productId';
  BagGroup get bagGroup => category.bagGroup;

  String nameFor(int qty) => qty == 1 ? name : (plural ?? '${name}s');

  ProductDefinition withShelf(String shelfId, int unlock) => ProductDefinition(
        productId: productId,
        name: name,
        plural: plural,
        category: category,
        subcategory: subcategory,
        barcodeId: barcodeId,
        priceValue: priceValue,
        art: art,
        packageVariant: packageVariant,
        weightable: weightable,
        unitWeightGrams: unitWeightGrams,
        storageType: storageType,
        defaultShelfId: shelfId,
        unlockLevel: unlock,
        heavy: heavy,
        fragile: fragile,
      );
}
